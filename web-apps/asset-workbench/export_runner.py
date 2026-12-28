from __future__ import annotations

import difflib
import ast
import hashlib
import json
import os
import queue
import re
import secrets
import shutil
import struct
import subprocess
import sys
import threading
import time
from pathlib import Path
from threading import Thread
from typing import Any, Callable


ROOT = Path(__file__).resolve().parents[2]
ASSET_ROOT = ROOT / "assets" / "blender"
FIREARM_EXPORT_ROOT = ASSET_ROOT / "Firearms"
PROP_EXPORT_ROOT = ASSET_ROOT / "PropsAndWorld"
MODEL_SPEC_ROOT = ROOT / "assets" / "model-requests"
ASSET_LIST_PATH = ROOT / "ASSET_PRODUCTION_LIST.md"
WEAPON_ASSETS_PATH = ROOT / "src" / "shared" / "WeaponAssets.luau"
MODEL_SECTION = "## BAGIAN 1: DAFTAR 3D MODEL"
UPLOAD_SCRIPT = ROOT / "tools" / "roblox-asset-uploader" / "upload_asset.py"
ASSET_KEY_PATTERN = re.compile(r"^[A-Za-z][A-Za-z0-9_]*$")
ASSET_ID_PATTERN = re.compile(r"^\d+$")
LOG_LIMIT = 24000
PROCESS_TIMEOUT_SECONDS = 900
MAX_EXPORTER_BYTES = 256 * 1024
MAX_GLB_BYTES = 100 * 1024 * 1024
MAX_TEXTURE_BYTES = 16 * 1024 * 1024
EXPORTER_NAME_PATTERN = re.compile(r"^build_[A-Za-z][A-Za-z0-9_]*\.py$")
PATCH_LOCK = threading.Lock()
IMPORT_LOCK = threading.Lock()
EXPORTER_LOCK = threading.Lock()
MODEL_SPEC_LOCK = threading.Lock()


def _relative_to_root(path: Path) -> str:
    try:
        return str(path.resolve().relative_to(ROOT))
    except ValueError as exc:
        raise ValueError("The selected file is outside the project.") from exc


def _read_text(path: Path) -> str:
    with path.open("r", encoding="utf-8", newline="") as file:
        return file.read()


def _split_cells(line: str) -> list[str]:
    return [cell.strip() for cell in line.strip().strip("|").split("|")]


def _cell_keys(cell: str) -> list[str]:
    return [
        key
        for key in re.findall(r"`([^`]+)`", cell)
        if ASSET_KEY_PATTERN.fullmatch(key)
    ]


def _find_glb_files() -> dict[str, Path]:
    found: dict[str, Path] = {}
    if not ASSET_ROOT.is_dir():
        return found

    for path in sorted(ASSET_ROOT.rglob("*.glb")):
        if "__pycache__" in path.parts:
            continue
        try:
            path.resolve().relative_to(ASSET_ROOT.resolve())
        except ValueError:
            continue
        found.setdefault(path.stem, path)
    return found


def _find_model_metrics() -> dict[str, dict[str, Any]]:
    metrics: dict[str, dict[str, Any]] = {}
    if not ASSET_ROOT.is_dir():
        return metrics
    for path in sorted(ASSET_ROOT.rglob("*metrics*.json")):
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, UnicodeDecodeError, json.JSONDecodeError):
            continue
        if not isinstance(data, dict):
            continue
        for key, entry in data.items():
            if (
                isinstance(key, str)
                and isinstance(entry, dict)
                and isinstance(entry.get("sizeStuds"), list)
                and len(entry["sizeStuds"]) == 3
            ):
                metrics.setdefault(key, entry)
    return metrics


def _is_two_handed_weapon(asset_key: str, description: str) -> bool:
    normalized_key = re.sub(r"(?<=[a-z0-9])(?=[A-Z])", " ", asset_key)
    normalized_key = re.sub(r"(?<=[a-z])(?=\d)|(?<=\d)(?=[a-z])", " ", normalized_key)
    key_words = normalized_key.lower().split()
    if any(term in key_words for term in ("pistol", "cleaver", "knife")):
        return False
    if "doublebarrel" in asset_key.lower() or any(
        term in key_words
        for term in ("rifle", "shotgun", "smg", "carbine", "sniper", "heavy", "bmg", "hammer")
    ):
        return True
    normalized_description = re.sub(r"[^a-z0-9]+", " ", description.lower())
    return any(
        phrase in normalized_description
        for phrase in ("two handed", "twohanded", "support grip", "two hand")
    )


def _default_model_folder(kind: str) -> Path:
    return FIREARM_EXPORT_ROOT if kind == "Weapon" else PROP_EXPORT_ROOT


def model_destination(asset: dict[str, Any]) -> Path:
    existing = asset.get("glb")
    if existing:
        path = (ROOT / existing).resolve()
        try:
            path.relative_to(ASSET_ROOT.resolve())
        except ValueError as exc:
            raise ValueError("The model file is outside the asset folder.") from exc
        return path
    return (_default_model_folder(asset["kind"]) / f"{asset['key']}.glb").resolve()


def read_inventory() -> list[dict[str, Any]]:
    if not ASSET_LIST_PATH.is_file():
        raise OSError(f"Asset list not found: {_relative_to_root(ASSET_LIST_PATH)}")

    lines = _read_text(ASSET_LIST_PATH).splitlines()
    in_model_section = False
    section_heading = ""
    category = ""
    skip_section = False
    force_props = False
    headers: list[str] | None = None
    glb_files = _find_glb_files()
    model_metrics = _find_model_metrics()
    inventory: list[dict[str, Any]] = []
    seen: set[str] = set()

    for line_number, line in enumerate(lines):
        if line.startswith("## "):
            if line == MODEL_SECTION:
                in_model_section = True
                headers = None
                continue
            if in_model_section:
                break

        if not in_model_section:
            continue

        heading = re.match(r"^(#{3,5})\s+(.+)$", line)
        if heading:
            level = len(heading.group(1))
            heading_text = heading.group(2).strip()
            headers = None
            if level == 3:
                section_heading = heading_text
                category = heading_text
                skip_section = "monster" in heading_text.lower()
                force_props = False
            else:
                category = heading_text
                lowered_heading = heading_text.lower()
                if "monster" in lowered_heading:
                    skip_section = True
                if any(term in lowered_heading for term in ("magazine", "amunisi")):
                    force_props = True
            continue

        if not line.startswith("|"):
            continue

        cells = _split_cells(line)
        normalized = [cell.strip().strip(":").lower() for cell in cells]
        if "status" in normalized:
            headers = cells
            continue
        if not headers or len(cells) != len(headers):
            continue
        if all(re.fullmatch(r":?-{3,}:?", cell.replace(" ", "")) for cell in cells):
            continue

        status_index = next(
            (i for i, header in enumerate(headers) if header.strip().lower() == "status"),
            None,
        )
        key_index = next(
            (
                i
                for i, header in enumerate(headers)
                if any(
                    term in header.lower()
                    for term in ("nama", "asset", "aset", "key", "part", "model")
                )
            ),
            None,
        )
        if status_index is None or key_index is None:
            continue

        keys = _cell_keys(cells[key_index])
        if not keys:
            continue
        if skip_section:
            continue

        priority_index = next(
            (i for i, header in enumerate(headers) if "prio" in header.lower()),
            None,
        )
        status_text = re.sub(r"\[[ xX]\]", "", cells[status_index]).strip()
        if "[x]" in cells[status_index].lower():
            status = "Done"
        elif "proposal" in status_text.lower():
            status = "Proposal"
        else:
            status = "Pending"

        priority = cells[priority_index] if priority_index is not None else ""
        if status == "Done" and priority_index is not None:
            priority = "Done"
        description = cells[-1]

        for key in keys:
            if key in seen:
                continue
            if key.lower().endswith(("_npc", "_outfit")):
                continue
            accessory_key = key.lower().startswith(
                ("mag_", "shell_", "cartridge_", "casing_", "ammopack_")
            )
            kind = (
                "Weapon"
                if "senjata" in section_heading.lower()
                and not force_props
                and not accessory_key
                else "Prop"
            )
            seen.add(key)
            glb_path = glb_files.get(key)
            metrics = model_metrics.get(key, {})
            inventory.append(
                {
                    "key": key,
                    "status": status,
                    "priority": priority,
                    "category": category,
                    "description": description,
                    "kind": kind,
                    "twoHanded": kind == "Weapon"
                    and _is_two_handed_weapon(key, description),
                    "glb": _relative_to_root(glb_path) if glb_path else None,
                    "targetPath": str(
                        model_destination(
                            {
                                "glb": _relative_to_root(glb_path) if glb_path else None,
                                "key": key,
                                "kind": kind,
                            }
                        ).relative_to(ROOT)
                    ),
                    "metrics": metrics,
                    "source_line": line_number,
                    "source_header": headers,
                    "source_keys": keys,
                }
            )

    return inventory


_MODEL_SPEC_DETAILS: dict[str, tuple[str, ...]] = {
    "ScrapCleaverBlade": (
        "Aset melee cleaver dengan panjang bilah 3.0 stud sesuai data sumber.",
        "Pastikan mata bilah dan siluet grip terbaca dari kamera third-person; jangan tambahkan titik grip kedua.",
    ),
    "BlockPistol": (
        "Pistol kompak yang sudah ada dengan magasin 12 butir dari pool Light.",
        "Pertahankan titik muzzle terukur dan pastikan magasin 12 butir terpisah cocok dengan magwell yang ada.",
    ),
    "BlockShotgun": (
        "Shotgun pump 12ga yang sudah ada dengan kapasitas enam shell.",
        "Reload dilakukan satu shell per langkah. Receiver, pump fore-end, area ejection, dan muzzle harus terbaca.",
    ),
    "BlockSMG": (
        "SMG yang sudah ada dengan kapasitas 28 butir dari pool Light.",
        "Gunakan konfigurasi dua tangan dan pastikan dudukan magasin cocok dengan `Mag_Light_SMG9_28`.",
    ),
    "HeavySniper": (
        "Sniper anti-materiel .50 BMG yang sudah ada, kapasitas lima butir, dengan scope balistik SHD 6x.",
        "Sejajarkan optic, stock, sisi bolt/ejection, magwell, dan muzzle; pertahankan koordinat muzzle dari sumber.",
    ),
    "FrontierRifle": (
        "Rifle gameplay untuk pool Heavy .308 dengan magasin delapan butir; tampilan saat ini masih dibuat dari Part.",
        "Bentuk siluet rifle dua tangan dengan stock, receiver, barrel, sight, fore-end, dan magwell magasin lepas.",
    ),
    "ScrapCombatKnife": (
        "Pisau melee pendek opsional dengan bilah 1.6 stud dan ayunan lebih cepat sesuai sumber.",
        "Jaga bilah dan grip satu tangan tetap jelas; panjang bilah bukan ukuran total model.",
    ),
    "ScrapGreatHammer": (
        "Senjata melee berat opsional dengan panjang 4.6 stud dan TearPower tinggi sesuai sumber.",
        "Buat perbandingan massa kepala dan gagang terbaca, serta sediakan titik grip support kedua pada gagang.",
    ),
    "ServicePistol9mm": (
        "Proposal pistol 9mm kompak dengan magasin lepas, sebagai pasangan visual `BlockPistol` .45.",
        "Pertahankan konfigurasi satu tangan; kapasitas magasin dan statistik gameplay belum disetujui.",
    ),
    "LightCarbine9mm": (
        "Proposal karabin 9mm pool Light dengan stock pendek, handguard, dan magasin lepas.",
        "Gunakan konfigurasi dua tangan. Sisakan ruang pada magwell dan tetapkan arah pemasangan magasin yang terlihat.",
    ),
    "LeverCarbine45": (
        "Proposal karabin .45 dengan lever-action dan receiver terbuka.",
        "Pilihan magasin internal atau tube belum diputuskan. Buat blockout receiver dan lever dulu, jangan modelkan kedua opsi.",
    ),
    "AutoShotgun12": (
        "Proposal shotgun semi-otomatis 12ga dengan magasin box lepas.",
        "Bedakan tata letak reload magasin dari reload shell satu per satu pada `BlockShotgun` pump.",
    ),
    "DoubleBarrel12": (
        "Proposal shotgun 12ga break-action dengan dua barrel.",
        "Saat action terbuka, tampilkan tepat dua posisi shell; jangan tambahkan magasin box atau pump.",
    ),
    "BattleRifle308": (
        "Proposal rifle .308 dengan receiver berat dan magasin box lepas.",
        "Fire mode dan statistik gameplay belum diputuskan. Jangan kunci detail eksternal sebelum keputusan disetujui.",
    ),
    "ScrapMarksmanRifle": (
        "Kandidat marksman rifle P3; konfigurasi dan siluet final belum dipilih di sumber.",
        "Buat blockout skala saja sampai gaya receiver, optic, magasin, dan konfigurasi gameplay disetujui.",
    ),
    "Bullpup50BMG": (
        "Proposal bullpup .50 BMG untuk pool AntiMateriel, dengan bipod ringkas dan magasin box.",
        "Letakkan magasin bullpup di belakang grip; lipat/simpan bipod pada pose preview utama.",
    ),
    "Bandage": (
        "Prop MedicalGear yang sudah ada, terlihat di tangan saat perawatan `[H]` dan pada display Shelter.",
        "Pertahankan siluet balutan ringkas dan offset origin terukur; jangan tambahkan simulasi kain lepas.",
    ),
    "Splint": (
        "Prop MedicalGear yang sudah ada, terlihat di tangan saat perawatan `[G]` dan pada display Shelter.",
        "Pertahankan profil bidai yang panjang dan offset ground-origin terukur.",
    ),
    "FieldMedkit": (
        "Prop MedicalGear yang sudah ada, terlihat saat perawatan `[J]` dan pada display Shelter.",
        "Pastikan bentuk kotak terbaca dari depan dan pertahankan offset ground-origin terukur.",
    ),
    "ExpeditionSatchel": (
        "Tas punggung rencana Phase 3 untuk membawa material monster.",
        "Tampilkan kompartemen utama, strap bahu, dan titik pemasangan yang masuk akal. Kapasitas, susunan kantong, dan hook runtime belum disetujui.",
    ),
    "FocusVisor": (
        "Kacamata/earpiece taktis rencana untuk Focus Scan `[C]`.",
        "Jaga area mata dan telinga tetap pas pada referensi kepala R15; jangan menutup wajah atau menambah perangkat yang tidak disebut.",
    ),
    "DuelTestDummy": (
        "Assembly dummy uji R15 yang sudah ada memakai head sack, torso pad, dan 13 dummy band pada 15 limb.",
        "Ini referensi assembly, bukan permintaan satu GLB skinned. Pertahankan part limb terpisah, pemasangan `WeldConstraint`, dan aturan nol `Motor6D`.",
    ),
    "IronWallGate": (
        "Gate perimeter baja selesai untuk keluarga dinding Safe Shelter/Ring 1.",
        "Jaga bukaan gate dan footprint dinding samping agar bertemu dengan `IronWall_Segment` dan `IronWall_CornerBastion` tanpa celah.",
    ),
    "IronWall_Segment": (
        "Segmen lurus modular yang selesai untuk perimeter baja tertutup.",
        "Pastikan kedua ujung modular sejajar pada tinggi dan ketebalan dinding; hindari dekorasi yang melintasi bidang sambungan.",
    ),
    "IronWall_CornerBastion": (
        "Bagian bastion sudut yang selesai untuk perimeter baja modular.",
        "Pertahankan dua bidang sambungan dinding siku dan siluet sudut lebih tinggi yang terukur pada GLB.",
    ),
    "WatchtowerPost_Gate": (
        "Rangka watchtower baja yang selesai dengan searchlight dan tag `WatchtowerPost`.",
        "Pastikan rangka, dudukan lampu, dan sisi tag terbaca; perilaku lampu tetap diatur oleh kode Roblox.",
    ),
    "ShelterMedicalStation": (
        "Stasiun medis Safe Shelter yang selesai dengan prompt restock gratis 6/4/2 dan display tiga item medis.",
        "Pastikan display terlihat dari arah kedatangan pemain dan bidang interaksi prompt tetap lapang.",
    ),
    "PerkBench": (
        "Bench Safe Shelter yang selesai dan membuka panel Mastery/Perks lewat prompt yang sudah ada.",
        "Jaga permukaan meja dan sisi interaksi depan tetap terbuka; jangan bake UI panel ke mesh.",
    ),
    "ConvoyDropOffBoard": (
        "Board drop-off selesai yang dipakai di lima POI fast-deploy sebelum Tactical Truck dibangun.",
        "Pastikan muka board terbaca dari arah kedatangan dan sisakan ruang untuk interaksi world yang ada.",
    ),
    "CiliwungHighwayBridge": (
        "Set jembatan dua carriageway selesai untuk Tanjung Barat dan Lenteng Agung, termasuk ramp jalan terintegrasi.",
        "Pertahankan sambungan deck-ke-ramp dan bentang longitudinal 288 stud yang terukur; buat collision deck sederhana untuk dilalui.",
    ),
    "CondetSuspensionFootbridge": (
        "Jembatan gantung baja-kayu selesai menuju Smuggler Camp.",
        "Pastikan deck menyambung, struktur kabel terbaca, dan bentang 116 stud bebas dari collision detail yang menyangkut pemain.",
    ),
    "SimatupangGlassTower": (
        "Tower high-rise selesai untuk Ring 1 dan Ring 2 dengan lobby berpilar yang bisa dilalui dari 360 derajat.",
        "Brief sumber meminta tower 118 stud dan clearance lobby minimal 14.2 stud. Metrics GLB mencatat tinggi 126.5 stud; pastikan dasar ukurannya sebelum mengubah aset.",
    ),
    "SimatupangMidOffice": (
        "Gedung kantor mid-rise brutalist selesai dengan arcade terbuka.",
        "Pertahankan tinggi 58 stud pada brief sumber dan arcade pejalan kaki. Metrics GLB mencatat tinggi 64.9 stud; cek apakah atap/base ikut dihitung sebelum mengubah aset.",
    ),
    "JakartaHighwaySignGantry": (
        "Gantry rambu jalan tol hijau Jasa Marga/JORR selesai dan ditempatkan sebagai set 12 instance.",
        "Hadapkan panel rambu ke arus lalu lintas dan jauhkan tiang dari jalur kendaraan; jangan gandakan seluruh set di satu model.",
    ),
    "WreckedTacticalPickup": (
        "Pickup taktis rusak yang selesai, digunakan sebagai cover kendaraan jalan di Ring 1/Ring 2.",
        "Pertahankan siluet pickup dan bounds terukur; jaga bukaan utama serta footprint agar cocok sebagai cover.",
    ),
    "WreckedJakartaMinibus": (
        "Minibus/Angkot Jakarta Selatan rusak yang selesai untuk prop cover.",
        "Pertahankan identitas minibus biru muda dan bounds terukur; kerusakan harus terbaca tanpa menutup footprint cover.",
    ),
    "JakartaJerseyBarrier": (
        "Set barrier Jersey beton selesai yang dipasang berulang di jalan Jakarta.",
        "Pertahankan panjang modular dan sambungan ujung yang stabil; gunakan collision sederhana sesuai footprint barrier.",
    ),
    "RukoRollingDoor_Enterable": (
        "Ruko Pasar Minggu selesai dan bisa dimasuki, dengan ruang CQB lantai dasar 13.9 stud dan pintu belakang.",
        "Jaga bukaan rolling door depan, pintu keluar belakang, dan jalur interior tetap terbuka; sisi jalan utama menghadap `-Z`.",
    ),
    "RukoRowBlock_Closed": (
        "Deretan ruko tertutup yang selesai dengan tiga fasad berbeda.",
        "Pertahankan variasi tiga fasad tetapi blok tetap tertutup dan tidak bisa dimasuki; hindari bukaan yang terlihat seperti interior walkable.",
    ),
    "KampungHouse_Breached": (
        "Rumah kampung dua lantai yang selesai dengan loteng jebol dan akses empat arah.",
        "Buat bagian jebol terlihat dari empat arah dan pertahankan jalur masuk yang bisa dilewati.",
    ),
    "KampungClusterBlock": (
        "Blok klaster kampung padat yang selesai untuk mengisi desa Ring 1/Ring 2.",
        "Buat variasi garis atap tetapi pertahankan footprint luar yang menyatu; jangan membuat interior bisa dimasuki tanpa permintaan terpisah.",
    ),
    "JakartaKampungPortal": (
        "Portal/penanda masuk gang kampung yang selesai.",
        "Jaga bukaan untuk pemain dan kendaraan, serta pertahankan kedalaman tipis agar tidak menjorok ke jalur.",
    ),
    "SmugglerCamp": (
        "Kelompok scene Smuggler Camp yang selesai. Baris sumber merinci canopy, crate, drum minyak, bounty board, pohon, dan underbrush sebagai aset terpisah.",
        "Perlakukan ini sebagai checklist scene dressing, bukan satu GLB besar. Pisahkan model komponen dan pertahankan catatan jumlah/penempatan dari sumber.",
    ),
    "Ring3ScorchedShell": (
        "Landmark shell hangus selesai dan dipasang 19 kali di tanjakan South Breach Ring 3.",
        "Pertahankan siluet terbakar dan bounds terukur; hadapkan sisi lebar ke jalur datang tanpa mempersempit rute.",
    ),
    "GroundZero_Ruins": (
        "Reruntuhan arena boss Ground Zero Ring 3 masih pending.",
        "Sumber hanya menetapkan fungsi arena Apex. Buat footprint modular dan serahkan perilaku hazard ke kode; tata letak, dimensi, dan jenis hazard perlu persetujuan.",
    ),
    "ArtisanWorkbench": (
        "Meja kerja senjata FrontierFort selesai untuk Safe Shelter dan Smuggler Camp.",
        "Pastikan permukaan kerja dan siluet alat las terbaca; jangan bake UI crafting atau prompt interaksi ke mesh.",
    ),
    "SalvageCrate": (
        "Crate loot scouting FrontierFort selesai dan terkait interaksi `[C]`.",
        "Jaga sambungan tutup dan badan crate terlihat serta pertahankan offset ground-origin; jangan tambahkan isi loot yang tidak disebut sumber.",
    ),
}

_MAGAZINE_SPEC_DETAILS: dict[str, tuple[str, ...]] = {
    "Mag_Light_Pistol45_12": (
        "Magasin lepas 12 butir pool Light untuk `BlockPistol`.",
        "Cocokkan dengan magwell dan titik drop pistol; buat bibir feed dan baseplate terbaca pada skala tangan.",
    ),
    "Mag_Light_SMG9_28": (
        "Magasin lengkung 28 butir untuk `BlockSMG` di pool Light bersama.",
        "Cocokkan siluet dan magwell magasin SMG; arah lengkung dan pemasangan harus jelas.",
    ),
    "Mag_Heavy308_8": (
        "Magasin lepas .308 delapan butir untuk `FrontierRifle`.",
        "Cocokkan magwell rifle dan posisi drop tool; jangan mengubah kapasitas.",
    ),
    "Mag_AntiMateriel50BMG_5": (
        "Magasin box lepas lima butir untuk `HeavySniper`.",
        "Cocokkan magwell HeavySniper dan pertahankan profil box untuk kapasitas lima butir.",
    ),
}

_ENVIRONMENT_MATERIAL_FAMILIES = {
    "CiliwungHighwayBridge": "JakartaInfrastructure",
    "CondetSuspensionFootbridge": "JakartaInfrastructure",
    "SimatupangGlassTower": "JakartaHighrise",
    "SimatupangMidOffice": "JakartaHighrise",
    "JakartaHighwaySignGantry": "JakartaInfrastructure",
    "WreckedTacticalPickup": "JakartaInfrastructure",
    "WreckedJakartaMinibus": "JakartaInfrastructure",
    "JakartaJerseyBarrier": "JakartaInfrastructure",
    "RukoRollingDoor_Enterable": "JakartaKampungRuko",
    "RukoRowBlock_Closed": "JakartaKampungRuko",
    "KampungHouse_Breached": "JakartaKampungRuko",
    "KampungClusterBlock": "JakartaKampungRuko",
    "JakartaKampungPortal": "JakartaKampungRuko",
    "Ring3ScorchedShell": "JakartaFoliageAndCamp",
    "ArtisanWorkbench": "FrontierFort",
    "SalvageCrate": "FrontierFort",
}


def _format_spec_number(value: Any) -> str:
    number = float(value)
    return "0" if number == 0 else f"{number:g}"


def _format_spec_vector(value: Any) -> str | None:
    if (
        not isinstance(value, list)
        or len(value) != 3
        or not all(isinstance(part, (int, float)) for part in value)
    ):
        return None
    return "(" + ", ".join(_format_spec_number(part) for part in value) + ")"


def _spec_design_details(asset: dict[str, Any]) -> tuple[str, ...]:
    key = asset["key"]
    if key in _MODEL_SPEC_DETAILS:
        return _MODEL_SPEC_DETAILS[key]
    if key in _MAGAZINE_SPEC_DETAILS:
        return _MAGAZINE_SPEC_DETAILS[key]
    if key.startswith("Shell_12GA_"):
        if key.endswith("_Live"):
            return (
                "Shell hidup 12ga untuk visual reload shotgun.",
                "Bedakan mulut shell berkerut dan warna badan shell dari hull kosong hasil ejection.",
            )
        return (
            "Hull kosong 12ga untuk ejection shotgun pump.",
            "Tampilkan mulut kosong/berkerut dan ujung primer; jangan sertakan projectile hidup.",
        )
    if key.startswith(("Cartridge_", "Casing_")):
        caliber = key.removeprefix("Cartridge_").removeprefix("Casing_")
        if key.startswith("Cartridge_"):
            return (
                f"Model cartridge {caliber} lengkap untuk pool amunisi yang sesuai.",
                "Satukan ujung projectile dan selongsong kuningan sebagai satu peluru utuh; jangan buat projectile lepas sebagai aset tambahan.",
            )
        return (
            f"Casing kosong {caliber} untuk visual ejection senjata yang sesuai.",
            "Tampilkan mulut casing, rim, dan ujung primer; jangan sertakan projectile agar tidak tertukar dengan peluru hidup.",
        )
    if key.startswith("AmmoPack_"):
        pool = key.removeprefix("AmmoPack_")
        return (
            f"Wadah pickup opsional untuk pool amunisi `{pool}`.",
            "Bentuk pickup dan hook gameplay belum diputuskan; gunakan blockout netral dan jangan mengarang desain final wadah.",
        )
    description = str(asset.get("description", "")).strip() or "Brief sumber belum tersedia."
    return (
        f"Profil desain khusus belum tersedia untuk `{key}`. Brief sumber: {description}",
        "Tinjau fungsi, skala, komponen, dan integrasi model sebelum menyetujui desain final atau upload.",
    )


def _spec_material_family(asset: dict[str, Any]) -> str | None:
    description = str(asset.get("description", ""))
    match = re.search(r"(?:4-Map\s+)?PBR\s+`([^`]+)`", description, re.IGNORECASE)
    if match:
        return match.group(1)
    key = asset["key"]
    category = str(asset.get("category", "")).lower()
    if asset["kind"] == "Weapon":
        return "Firearms" if key != "ScrapCleaverBlade" else "ScrapCleaverBlade"
    if key.startswith(("Mag_", "Shell_", "Cartridge_", "Casing_")):
        return "Firearms"
    if category.startswith("1.3") or key in {"Bandage", "Splint", "FieldMedkit"}:
        return "MedicalGear"
    return _ENVIRONMENT_MATERIAL_FAMILIES.get(key)


def model_request_spec(asset: dict[str, Any]) -> str:
    key = asset["key"]
    metrics = asset.get("metrics") or {}
    description = re.sub(r"\s+", " ", str(asset.get("description", ""))).strip()
    design_details = _spec_design_details(asset)
    material_family = _spec_material_family(asset)
    dimensions = _format_spec_vector(metrics.get("sizeStuds"))
    measured_mesh = []
    if isinstance(metrics.get("verts"), int):
        measured_mesh.append(f"{metrics['verts']:,} vertices")
    if isinstance(metrics.get("tris"), int):
        measured_mesh.append(f"{metrics['tris']:,} triangles")
    mesh_offset = _format_spec_vector(metrics.get("robloxMeshOffsetFromHandle"))
    center_offset = _format_spec_vector(
        metrics.get("robloxCenterOffsetFromGroundOrigin")
        or metrics.get("robloxCenterOffsetFromOrigin")
    )
    muzzle_offset = _format_spec_vector(metrics.get("robloxMuzzleFromHandle"))
    related_keys = [name for name in asset.get("source_keys", []) if name != key]
    is_composite = key in {"DuelTestDummy", "SmugglerCamp"}

    if asset["status"] == "Done" and asset.get("glb"):
        state_note = "Selesai dan memiliki GLB lokal. Gunakan bagian ini sebagai spesifikasi referensi; jangan mengganti aset kecuali ada revisi yang disetujui."
    elif asset["status"] == "Done":
        state_note = "Daftar sumber menandai aset selesai, tetapi GLB tunggal tidak terdaftar secara lokal. Verifikasi perakitan/komponen yang ada sebelum meminta mesh baru."
    elif asset["status"] == "Proposal":
        state_note = "Masih proposal. Jangan menambahkannya ke senjata aktif, mengarang statistik, atau mengisi AssetId sebelum desain dan integrasi disetujui."
    else:
        state_note = "Masih pending. Ikuti brief sumber; keputusan yang belum tercatat harus disetujui sebelum final mesh."

    if asset["kind"] == "Weapon":
        geometry_note = "Buat satu mesh utama firearm/melee. Aksesori yang memiliki AssetKey sendiri tetap diekspor sebagai file terpisah dan harus cocok secara fisik."
        collision_note = "Mesh senjata adalah visual tool. Pertahankan hitbox, raycast, muzzle, dan respons fisik pada implementasi Roblox yang ada; jangan menambah hitbox gameplay dari mesh visual."
        axis_note = "Di Blender, `+Y` menuju muzzle dan `+Z` ke atas. Letakkan grip utama pada origin; catat konversi sumbu Roblox di metadata/titik attachment tanpa memutar geometri secara terpisah."
        attachment_lines = [
            "## 4. Titik grip, pivot, dan orientasi",
            "",
            "- Unit: 1 Blender unit = 1 stud. Titik `Handle` utama berada di `(0, 0, 0)`.",
            "- Blender `+Y` menuju muzzle dan `+Z` ke atas. Catat rotasi grip agar hasil equip sejajar dengan pose R15.",
            f"- Offset mesh dari `Handle` yang terukur: `{mesh_offset or 'belum tersedia; ukur dan simpan di metrics JSON'}`.",
            f"- Titik muzzle dari `Handle` pada Roblox local X/Y/Z: `{muzzle_offset or 'belum tersedia; ukur di ujung barrel dan simpan di metrics JSON'}`.",
        ]
        if asset.get("twoHanded"):
            attachment_lines.append(
                "- `SecondHandle`: wajib di titik grip support pada handguard/fore-end/gagang; ukur posisi dan orientasinya setelah dicocokkan dengan tangan kiri R15."
            )
        else:
            attachment_lines.append(
                "- Satu titik grip utama; tidak perlu titik grip support kedua."
            )
        attachment_lines.extend(
            [
                "- Tandai magwell, arah magazine insertion, dan sisi ejection di metrics bila mekanismenya relevan.",
                "",
            ]
        )
    else:
        geometry_note = "Pisahkan hanya komponen yang perlu bergerak, berinteraksi, memakai material berbeda, atau memiliki collider berbeda. Jangan mengubah prop statis menjadi rig animasi tanpa hook dari sumber."
        collision_note = "Tentukan collision sesuai fungsi aset: collider sederhana hanya pada permukaan yang harus menahan/menghalangi pemain; detail visual kecil jangan sampai menyangkut karakter. Untuk gear karakter/prop yang dipegang, ikuti attachment dan collision state runtime yang ada."
        axis_note = "Catat arah depan, sisi interaksi, titik tumpu, dan origin. Untuk prop dunia, gunakan ground-origin stabil; untuk gear karakter, sejajarkan dengan referensi limb/tangan yang sesuai."
        attachment_lines = [
            "## 4. Pivot, pemasangan, dan orientasi",
            "",
            "- Titik grip senjata tidak berlaku untuk prop ini.",
            f"- Offset pusat/origin yang terukur: `{center_offset or 'belum tersedia; pilih titik tumpu sesuai fungsi lalu catat di metrics JSON'}`.",
            f"- {axis_note}",
            "- Jangan menambah titik grip atau attachment gameplay baru pada prop kecuali hook-nya tercatat dan disetujui.",
            "",
        ]

    if is_composite:
        output_line = "- Output GLB tunggal: tidak diminta; perlakukan sebagai brief assembly/scene."
    else:
        output_line = f"- Output GLB: `{asset['targetPath']}`."
    target_line = (
        "- Target output Blender: tidak berlaku untuk scene/assembly composite."
        if is_composite
        else f"- Target output Blender: `{asset['targetPath']}`"
    )
    family_line = (
        f"- Keluarga material dari sumber: `{material_family}`."
        if material_family
        else "- Keluarga material belum ditetapkan sumber; pilih keluarga proyek yang sudah ada sebelum final texture."
    )
    dimension_line = (
        f"- Bounds terukur X x Y x Z: `{dimensions}` studs."
        if dimensions
        else "- Bounds target: belum ditetapkan di sumber. Tentukan dari skala R15 atau prop pembanding yang sudah ada, lalu isi `sizeStuds` sebelum export final."
    )
    mesh_line = (
        f"- Kompleksitas GLB terukur: {', '.join(measured_mesh)}."
        if measured_mesh
        else "- Budget mesh numerik: belum ditetapkan sumber. Setujui setelah blockout dan catat jumlah vertex/triangle di metrics JSON."
    )
    pivot_line = (
        f"- Offset mesh terhadap `Handle`: `{mesh_offset}` Roblox local studs."
        if mesh_offset
        else (
            f"- Offset pusat prop yang tersimpan: `{center_offset}` Roblox studs."
            if center_offset
            else "- Pivot belum terukur. Pilih origin yang sesuai fungsi, lalu catat offset-nya di metrics JSON."
        )
    )

    lines = [
        f"# Spesifikasi Produksi Model: `{key}`",
        "",
        f"- Tipe aset: {asset['kind']}",
        f"- Kategori sumber: {asset['category']}",
        f"- Status produksi: {asset['status']}",
        f"- GLB lokal saat ini: `{asset.get('glb') or 'tidak terdaftar'}`",
        target_line,
        f"- Status penggunaan: {state_note}",
        "",
        "## 1. Fungsi dan batas desain",
        "",
        f"- Brief sumber: {description}",
        *[f"- {detail}" for detail in design_details],
    ]
    if related_keys:
        lines.append(
            f"- Key lain pada baris sumber yang sama: {', '.join(f'`{name}`' for name in related_keys)}. Jangan gabungkan model-model itu ke GLB ini."
        )
    lines.extend(
        [
            "",
            "## 2. Dimensi dan bukti model",
            "",
            "- Unit produksi: Blender unit = Roblox stud. Urutan bounds: X (lebar), Y (tinggi), Z (panjang/kedalaman).",
            dimension_line,
            mesh_line,
            pivot_line,
        ]
    )
    if not dimensions or not measured_mesh:
        lines.append(
            "- Gate sebelum upload: lengkapi bounds, jumlah vertex/triangle, pivot/center offset, dan preview render; jangan mengganti nilai yang belum ada dengan angka tebakan."
        )
    lines.extend(
        [
            "",
            "## 3. Geometri dan batas komponen",
            "",
            f"- {geometry_note}",
            "- Bersihkan topology, normal, UV, dan transform sebelum export. Hindari detail yang tidak terbaca pada skala kamera game.",
            "- Bila komponen bergerak atau dilepas, pastikan kontrak mekaniknya ada di source; bila belum, kirim blockout dan tandai keputusan yang menunggu approval.",
            "",
            *attachment_lines,
            "## 5. Material dan tekstur",
            "",
            family_line,
            "- Bake tekstur ke UV image, jangan mengandalkan shader prosedural yang hanya tampil di Blender.",
            "- Jika keluarga sumber menyebut 4-map PBR, sertakan `ColorMap`, `NormalMap`, `MetalnessMap`, dan `RoughnessMap` sesuai resolusi keluarga tersebut.",
            "- Untuk senjata, siapkan Albedo RGB standalone 512 x 512 sebagai Decal fallback Open Cloud; jangan mengandalkan TexturePack GLB sebagai satu-satunya sumber warna.",
            "",
            "## 6. Integrasi Roblox dan collision",
            "",
            f"- {collision_note}",
            "- Pertahankan key aset dan nama file persis seperti di atas. Jangan menambahkan ID cloud, status Done, atau hook gameplay yang tidak tercantum di source.",
            "- Untuk model yang sudah selesai, gunakan metrik dan file lokal sebagai acuan; setiap perubahan bentuk atau pivot harus diperlakukan sebagai revisi.",
            "",
            "## 7. Blender, export, dan QA",
            "",
            "- Produksi dengan Blender 5.2 dan `bpy`; apply transform sebelum export, periksa normal/UV, dan triangulasi hasil agar mesh konsisten di Roblox.",
            output_line,
            "- Metrics JSON wajib mencatat `sizeStuds`, jumlah vertex/triangle, pivot offset, serta titik muzzle/grip untuk senjata bila berlaku.",
            "- Preview wajib: depan, samping, atas, 3/4, dan perbandingan skala. Gunakan dummy R15 untuk gear/senjata dan konteks gameplay untuk prop dunia.",
            "- Review silhouette, orientasi, collision footprint, UV seams, dan Albedo sebelum upload. Jangan upload sebelum preview lolos inspeksi.",
            "",
        ]
    )
    return "\n".join(lines)


def generate_model_request_specs() -> dict[str, Any]:
    assets = read_inventory()
    created: list[str] = []
    existing: list[str] = []
    MODEL_SPEC_ROOT.mkdir(parents=True, exist_ok=True)
    with MODEL_SPEC_LOCK:
        for asset in assets:
            path = (MODEL_SPEC_ROOT / f"{asset['key']}.md").resolve()
            try:
                path.relative_to(MODEL_SPEC_ROOT.resolve())
            except ValueError as exc:
                raise ValueError("Model request path must stay in the approved folder.") from exc
            if path.exists():
                existing.append(asset["key"])
                continue
            try:
                with path.open("x", encoding="utf-8", newline="") as file:
                    file.write(model_request_spec(asset))
            except FileExistsError:
                existing.append(asset["key"])
            else:
                created.append(asset["key"])
    try:
        directory = str(MODEL_SPEC_ROOT.relative_to(ROOT))
    except ValueError:
        directory = MODEL_SPEC_ROOT.name
    return {
        "directory": directory,
        "created": created,
        "existing": existing,
        "total": len(assets),
    }


def get_asset(asset_key: str) -> dict[str, Any]:
    if not ASSET_KEY_PATTERN.fullmatch(asset_key):
        raise ValueError("Invalid asset key.")
    for asset in read_inventory():
        if asset["key"] == asset_key:
            return asset
    raise ValueError(f"{asset_key} is not present in the model production list.")


def list_export_scripts() -> list[dict[str, str]]:
    if not FIREARM_EXPORT_ROOT.is_dir():
        return []

    scripts: list[dict[str, str]] = []
    for path in sorted(FIREARM_EXPORT_ROOT.glob("build_*.py")):
        if not path.is_file():
            continue
        try:
            path.resolve().relative_to(FIREARM_EXPORT_ROOT.resolve())
        except ValueError:
            continue
        scripts.append(
            {
                "name": path.name,
                "path": _relative_to_root(path),
                "label": path.stem.replace("build_", "").replace("_", " ").title(),
            }
        )
    return scripts


def _resolve_export_script(script_name: str) -> Path:
    if Path(script_name).name != script_name or not script_name.endswith(".py"):
        raise ValueError("Choose an exporter from the listed scripts.")
    allowed = {script["name"] for script in list_export_scripts()}
    if script_name not in allowed:
        raise ValueError("That exporter is not in the approved Firearms folder.")
    script_path = (FIREARM_EXPORT_ROOT / script_name).resolve()
    try:
        script_path.relative_to(FIREARM_EXPORT_ROOT.resolve())
    except ValueError as exc:
        raise ValueError("Exporter path must stay inside the approved Firearms folder.") from exc
    if not script_path.is_file():
        raise OSError(f"Exporter not found: {_relative_to_root(script_path)}")
    return script_path


def save_export_script(script_name: str, source: str) -> dict[str, str]:
    if (
        Path(script_name).name != script_name
        or not EXPORTER_NAME_PATTERN.fullmatch(script_name)
    ):
        raise ValueError("Exporter name must look like build_AssetKey.py.")
    if not isinstance(source, str) or not source.strip():
        raise ValueError("Paste Python code or choose a non-empty .py file.")
    source = source.removeprefix("\ufeff")
    if len(source.encode("utf-8")) > MAX_EXPORTER_BYTES:
        raise ValueError("Exporter scripts must be 256 KB or smaller.")
    try:
        ast.parse(source, filename=script_name)
    except SyntaxError as exc:
        raise ValueError(
            f"Python syntax error on line {exc.lineno}: {exc.msg}"
        ) from exc

    if not FIREARM_EXPORT_ROOT.is_dir():
        raise OSError("The approved Firearms exporter folder does not exist.")
    script_path = (FIREARM_EXPORT_ROOT / script_name).resolve()
    try:
        script_path.relative_to(FIREARM_EXPORT_ROOT.resolve())
    except ValueError as exc:
        raise ValueError("Exporter path must stay inside the approved Firearms folder.") from exc

    with EXPORTER_LOCK:
        if script_path.exists():
            raise FileExistsError(
                f"{script_name} already exists. Choose a new name to avoid overwriting it."
            )
        with script_path.open("x", encoding="utf-8", newline="") as file:
            file.write(source)
    return {"name": script_name}


def _blender_executable() -> str:
    configured = os.environ.get("BLENDER_EXE", "").strip()
    if configured:
        candidate = Path(configured).expanduser()
        if not candidate.is_file():
            raise OSError("BLENDER_EXE is set, but the file does not exist.")
        return str(candidate)
    executable = shutil.which("blender")
    if not executable:
        raise OSError(
            "Blender was not found on PATH. Set BLENDER_EXE to blender.exe and restart the app."
        )
    return executable


def _sanitize_log(line: str) -> str:
    safe_line = line.rstrip("\r\n")
    for secret_name in ("ROBLOX_API_KEY",):
        secret = os.environ.get(secret_name)
        if secret:
            safe_line = safe_line.replace(secret, "[redacted]")
    safe_line = re.sub(
        r"(?i)(ROBLOX_API_KEY\s*[=:]\s*)\S+",
        r"\1[redacted]",
        safe_line,
    )
    safe_line = re.sub(r"(?i)(x-api-key\s*[:=]\s*)\S+", r"\1[redacted]", safe_line)
    return safe_line[:2000]


def _run_process(
    command: list[str],
    on_log: Callable[[str], None],
    *,
    timeout_seconds: int = PROCESS_TIMEOUT_SECONDS,
    env: dict[str, str] | None = None,
) -> list[str]:
    process = subprocess.Popen(
        command,
        cwd=ROOT,
        env=env,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
        bufsize=1,
        shell=False,
    )
    if process.stdout is None:
        raise OSError("Could not read the process output.")

    output_queue: queue.Queue[str | None] = queue.Queue()
    output_lines: list[str] = []

    def collect_output() -> None:
        for line in process.stdout:
            output_queue.put(line)
        output_queue.put(None)

    reader = Thread(target=collect_output, daemon=True)
    reader.start()
    deadline = time.monotonic() + timeout_seconds
    stream_finished = False

    while not stream_finished or process.poll() is None:
        if time.monotonic() >= deadline:
            process.terminate()
            try:
                process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
            reader.join(timeout=3)
            raise TimeoutError("The process exceeded its 15-minute time limit.")

        try:
            line = output_queue.get(timeout=0.2)
        except queue.Empty:
            continue

        if line is None:
            stream_finished = True
            continue

        safe_line = _sanitize_log(line)
        if len(output_lines) == 10000:
            output_lines.pop(0)
        output_lines.append(safe_line)
        on_log(safe_line)

    reader.join(timeout=3)
    return_code = process.wait()
    if return_code != 0:
        raise RuntimeError(f"Process exited with code {return_code}.")
    return output_lines


def run_export(
    script_name: str, asset_key: str, on_log: Callable[[str], None]
) -> dict[str, str]:
    asset = get_asset(asset_key)
    script_path = _resolve_export_script(script_name)
    output_path = model_destination(asset)
    blender = _blender_executable()

    on_log(f"Starting Blender exporter: {script_name}")
    environment = os.environ.copy()
    environment["ASSET_KEY"] = asset_key
    environment["ASSET_OUTPUT_PATH"] = str(output_path)
    environment["ASSET_OUTPUT_DIR"] = str(output_path.parent)
    _run_process(
        [blender, "--background", "--python", str(script_path)],
        on_log,
        env=environment,
    )

    if not output_path.is_file():
        raise OSError(
            f"The exporter finished, but did not create {output_path.name} at "
            f"{_relative_to_root(output_path)}. Use ASSET_OUTPUT_PATH in the exporter."
        )
    asset["glb"] = _relative_to_root(output_path)
    return {"glb": asset["glb"], "assetKey": asset_key}


def _upload_asset_file(
    file_path: Path,
    display_name: str,
    description: str,
    on_log: Callable[[str], None],
    *,
    asset_type: str = "",
) -> str:
    if not UPLOAD_SCRIPT.is_file():
        raise OSError(f"Uploader not found: {_relative_to_root(UPLOAD_SCRIPT)}")

    command = [
        sys.executable,
        str(UPLOAD_SCRIPT),
        str(file_path),
        "--name",
        display_name,
        "--desc",
        description,
    ]
    if asset_type:
        command.extend(["--type", asset_type])
    output = _run_process(command, on_log)
    for line in output:
        match = re.search(r"\bUPLOAD_SUCCESS\s+\|\s+assetId=(\d+)", line)
        if match:
            return match.group(1)
    raise RuntimeError(f"Uploader returned success without an ID for {display_name}.")


def run_upload(
    asset_key: str,
    on_log: Callable[[str], None],
    texture_path: Path | None = None,
) -> dict[str, str]:
    asset = get_asset(asset_key)
    glb_path = model_file(asset_key)
    texture_asset_id: str | None = None
    if texture_path is not None:
        if not texture_path.is_file():
            raise OSError("Selected texture file is no longer available.")
        if texture_path.suffix.lower() not in {".png", ".jpg", ".jpeg"}:
            raise ValueError("Upload texture must be a PNG or JPEG image.")
        if texture_path.stat().st_size > MAX_TEXTURE_BYTES:
            raise ValueError("Upload texture must be 16 MB or smaller.")
        on_log(f"Uploading Albedo texture for {asset_key}.")
        texture_asset_id = _upload_asset_file(
            texture_path,
            f"{asset_key}_Albedo",
            f"Beyond the Wall Albedo texture for {asset_key}",
            on_log,
            asset_type="Decal",
        )
        on_log(f"Albedo texture uploaded | assetId={texture_asset_id}")

    on_log(f"Uploading {_relative_to_root(glb_path)} to Roblox Open Cloud.")
    try:
        asset_id = _upload_asset_file(
            glb_path,
            asset_key,
            f"Beyond the Wall {asset['kind'].lower()} model {asset_key}",
            on_log,
        )
    except (OSError, RuntimeError, TimeoutError, ValueError) as exc:
        if texture_asset_id:
            raise RuntimeError(
                f"Model upload failed after Albedo texture asset {texture_asset_id} "
                "was created. The texture is not yet registered in the project."
            ) from exc
        raise
    result = {"assetKey": asset_key, "assetId": asset_id}
    if texture_asset_id:
        result["textureAssetId"] = texture_asset_id
    return result


def import_glb(asset_key: str, content: bytes, *, overwrite: bool) -> dict[str, str]:
    asset = get_asset(asset_key)
    if not content or len(content) > MAX_GLB_BYTES:
        raise ValueError("GLB file must be between 1 byte and 100 MB.")
    if len(content) < 20:
        raise ValueError("This file is too small to be a valid GLB 2.0 model.")
    magic, version, declared_length = struct.unpack_from("<4sII", content, 0)
    if magic != b"glTF" or version != 2 or declared_length != len(content):
        raise ValueError("Choose a valid binary glTF 2.0 (.glb) file.")
    json_length, json_type = struct.unpack_from("<II", content, 12)
    json_end = 20 + json_length
    if json_type != 0x4E4F534A or json_end > len(content):
        raise ValueError("The GLB does not contain a valid JSON header chunk.")
    try:
        glb_header = json.loads(content[20:json_end].decode("utf-8").rstrip(" \t\r\n\0"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError("The GLB model header is not valid JSON.") from exc
    if not isinstance(glb_header, dict) or not isinstance(glb_header.get("asset"), dict):
        raise ValueError("The GLB model header is missing its asset metadata.")

    destination = model_destination(asset)
    try:
        destination.relative_to(ASSET_ROOT.resolve())
    except ValueError as exc:
        raise ValueError("GLB path must stay inside the approved asset folder.") from exc

    temporary_path = destination.with_name(
        f".{destination.name}.{secrets.token_hex(8)}.tmp"
    )
    with IMPORT_LOCK:
        if destination.exists() and not overwrite:
            raise FileExistsError(
                f"{asset_key}.glb already exists. Confirm replacement before importing."
            )
        try:
            destination.parent.mkdir(parents=True, exist_ok=True)
            temporary_path.write_bytes(content)
            os.replace(temporary_path, destination)
        except OSError:
            if temporary_path.exists():
                temporary_path.unlink()
            raise
    return {
        "assetKey": asset_key,
        "filename": destination.name,
        "path": str(destination.relative_to(ROOT)),
    }


def texture_file_suffix(content_type: str, content: bytes) -> str:
    if not content or len(content) > MAX_TEXTURE_BYTES:
        raise ValueError("Texture image must be between 1 byte and 16 MB.")
    if content_type == "image/png" and content.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"
    if content_type == "image/jpeg" and content.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    raise ValueError("Texture must be a valid PNG or JPEG image.")


def _sha256(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _update_registry_entry(
    registry_lines: list[str], key: str, asset_id: str
) -> None:
    pattern = re.compile(rf"^(\s*{re.escape(key)}\s*=\s*)\d+(\s*,.*)$")
    matches = [
        index for index, line in enumerate(registry_lines) if pattern.match(line)
    ]
    if len(matches) > 1:
        raise ValueError(f"{key} has multiple entries in WeaponAssets.luau.")
    if matches:
        index = matches[0]
        registry_lines[index] = pattern.sub(
            rf"\g<1>{asset_id}\g<2>", registry_lines[index], count=1
        )
        return

    table_end = next(
        (index for index, line in enumerate(registry_lines) if line.strip() == "})"),
        None,
    )
    if table_end is None:
        raise ValueError("Could not find the end of the asset registry table.")
    registry_lines.insert(table_end, f"\t{key} = {asset_id},")


def build_upload_patch(
    asset_key: str,
    asset_id: str,
    texture_asset_id: str | None = None,
) -> dict[str, Any]:
    if not ASSET_KEY_PATTERN.fullmatch(asset_key):
        raise ValueError("Invalid asset key for patch.")
    if not ASSET_ID_PATTERN.fullmatch(asset_id):
        raise ValueError("Asset ID must contain digits only.")
    if texture_asset_id is not None and not ASSET_ID_PATTERN.fullmatch(
        texture_asset_id
    ):
        raise ValueError("Texture asset ID must contain digits only.")

    inventory = read_inventory()
    asset = next((row for row in inventory if row["key"] == asset_key), None)
    if asset is None:
        raise ValueError("The asset key is no longer present in the production list.")

    old_registry = _read_text(WEAPON_ASSETS_PATH)
    newline = "\r\n" if "\r\n" in old_registry else "\n"
    registry_lines = old_registry.splitlines()
    _update_registry_entry(registry_lines, asset_key, asset_id)
    texture_key = f"{asset_key}_AlbedoDecal"
    if texture_asset_id is not None:
        _update_registry_entry(registry_lines, texture_key, texture_asset_id)
    new_registry = newline.join(registry_lines) + (
        newline if old_registry.endswith(("\n", "\r")) else ""
    )

    old_asset_list = _read_text(ASSET_LIST_PATH)
    new_asset_list = old_asset_list
    if len(asset["source_keys"]) == 1:
        asset_list_newline = "\r\n" if "\r\n" in old_asset_list else "\n"
        list_lines = old_asset_list.splitlines()
        row_index = asset["source_line"]
        row = _split_cells(list_lines[row_index])
        headers = asset["source_header"]
        status_index = next(
            i for i, header in enumerate(headers) if header.strip().lower() == "status"
        )
        priority_index = next(
            (i for i, header in enumerate(headers) if "prio" in header.lower()),
            None,
        )
        status_value = "[x]" if priority_index is not None else "[x] Done"
        if "`" in row[status_index]:
            status_value = f"`{status_value}`"
        row[status_index] = status_value
        if priority_index is not None:
            row[priority_index] = "Done"

        last_cell = row[-1]
        if re.search(r"AssetId:\s*\d+", last_cell):
            row[-1] = re.sub(r"AssetId:\s*\d+", f"AssetId: {asset_id}", last_cell)
        else:
            row[-1] = f"{last_cell} AssetId: {asset_id}."
        if texture_asset_id is not None:
            if re.search(r"AlbedoAssetId:\s*\d+", row[-1]):
                row[-1] = re.sub(
                    r"AlbedoAssetId:\s*\d+",
                    f"AlbedoAssetId: {texture_asset_id}",
                    row[-1],
                )
            else:
                row[-1] = f"{row[-1]} AlbedoAssetId: {texture_asset_id}."
        list_lines[row_index] = "| " + " | ".join(row) + " |"
        new_asset_list = asset_list_newline.join(list_lines) + (
            asset_list_newline if old_asset_list.endswith(("\n", "\r")) else ""
        )

    replacements = {
        "src/shared/WeaponAssets.luau": (old_registry, new_registry),
    }
    if new_asset_list != old_asset_list:
        replacements["ASSET_PRODUCTION_LIST.md"] = (old_asset_list, new_asset_list)

    files: dict[str, dict[str, str]] = {}
    diff_lines: list[str] = []
    for relative_path, (old_content, new_content) in replacements.items():
        if old_content == new_content:
            continue
        files[relative_path] = {
            "sha256": _sha256(old_content),
            "old": old_content,
            "new": new_content,
        }
        diff_lines.extend(
            difflib.unified_diff(
                old_content.splitlines(keepends=True),
                new_content.splitlines(keepends=True),
                fromfile=f"a/{relative_path}",
                tofile=f"b/{relative_path}",
            )
        )

    if not files:
        raise ValueError("The uploaded ID already matches the project registry.")

    note_parts = []
    if texture_asset_id is not None:
        note_parts.append(
            f"Albedo decal {texture_asset_id} is included in this patch."
        )
    if len(asset["source_keys"]) > 1:
        note_parts.append(
            "The asset list row groups several model keys. Its status was left unchanged."
        )

    return {
        "token": secrets.token_urlsafe(24),
        "assetKey": asset_key,
        "assetId": asset_id,
        "textureAssetId": texture_asset_id,
        "files": files,
        "diff": "".join(diff_lines),
        "note": " ".join(note_parts),
    }


def apply_upload_patch(patch: dict[str, Any]) -> None:
    files = patch.get("files")
    if not isinstance(files, dict) or not files:
        raise ValueError("The patch has no file changes.")

    prepared: list[tuple[Path, str, str]] = []
    for relative_path, entry in files.items():
        if relative_path == "src/shared/WeaponAssets.luau":
            path = WEAPON_ASSETS_PATH
        elif relative_path == "ASSET_PRODUCTION_LIST.md":
            path = ASSET_LIST_PATH
        else:
            raise ValueError("The patch contains an unsupported file path.")
        current = _read_text(path)
        if _sha256(current) != entry.get("sha256"):
            raise ValueError(
                f"{relative_path} changed after the preview. Generate a fresh patch."
            )
        new_content = entry.get("new")
        if not isinstance(new_content, str):
            raise ValueError("Patch content is invalid.")
        prepared.append((path, current, new_content))

    temporary_paths: list[Path] = []
    replaced: list[tuple[Path, str]] = []
    with PATCH_LOCK:
        try:
            for path, current, new_content in prepared:
                if _sha256(_read_text(path)) != _sha256(current):
                    raise ValueError(
                        f"{_relative_to_root(path)} changed while applying the patch."
                    )
                temporary_path = path.with_name(
                    f".{path.name}.{secrets.token_hex(8)}.tmp"
                )
                temporary_path.write_text(new_content, encoding="utf-8", newline="")
                temporary_paths.append(temporary_path)

            for (path, old_content, _), temporary_path in zip(
                prepared, temporary_paths
            ):
                os.replace(temporary_path, path)
                replaced.append((path, old_content))
        except (OSError, ValueError):
            for path, old_content in reversed(replaced):
                rollback_path = path.with_name(
                    f".{path.name}.{secrets.token_hex(8)}.rollback"
                )
                rollback_path.write_text(old_content, encoding="utf-8", newline="")
                os.replace(rollback_path, path)
            for temporary_path in temporary_paths:
                if temporary_path.exists():
                    temporary_path.unlink()
            raise


class JobManager:
    def __init__(self) -> None:
        self._jobs: dict[str, dict[str, Any]] = {}
        self._lock = threading.Lock()

    def start(
        self,
        kind: str,
        asset_key: str,
        script_name: str = "",
        texture_path: Path | None = None,
    ) -> dict[str, str]:
        if kind not in {"export", "upload"}:
            raise ValueError("Unsupported job type.")
        get_asset(asset_key)
        if kind == "export":
            _resolve_export_script(script_name)
            if texture_path is not None:
                raise ValueError("Textures can only be included in an upload job.")
        if texture_path is not None and not texture_path.is_file():
            raise ValueError("Selected texture file is no longer available.")

        job_id = secrets.token_urlsafe(16)
        job = {
            "id": job_id,
            "kind": kind,
            "assetKey": asset_key,
            "status": "queued",
            "logs": [],
            "result": None,
            "patch": None,
            "error": None,
        }
        with self._lock:
            self._jobs[job_id] = job

        Thread(
            target=self._run_job,
            args=(job_id, kind, asset_key, script_name, texture_path),
            daemon=True,
        ).start()
        return {"jobId": job_id}

    def _append_log(self, job_id: str, line: str) -> None:
        with self._lock:
            job = self._jobs[job_id]
            job["logs"].append(line[:2000])
            total = sum(len(item) for item in job["logs"])
            while total > LOG_LIMIT and job["logs"]:
                total -= len(job["logs"].pop(0))

    def _run_job(
        self,
        job_id: str,
        kind: str,
        asset_key: str,
        script_name: str,
        texture_path: Path | None,
    ) -> None:
        with self._lock:
            self._jobs[job_id]["status"] = "running"
        try:
            if kind == "export":
                result = run_export(
                    script_name,
                    asset_key,
                    lambda line: self._append_log(job_id, line),
                )
                patch = None
            else:
                result = run_upload(
                    asset_key,
                    lambda line: self._append_log(job_id, line),
                    texture_path,
                )
                patch = build_upload_patch(
                    asset_key,
                    result["assetId"],
                    result.get("textureAssetId"),
                )
            with self._lock:
                self._jobs[job_id]["result"] = result
                self._jobs[job_id]["patch"] = patch
                self._jobs[job_id]["status"] = "completed"
        except (OSError, RuntimeError, TimeoutError, ValueError) as exc:
            self._append_log(job_id, str(exc))
            with self._lock:
                self._jobs[job_id]["status"] = "failed"
                self._jobs[job_id]["error"] = str(exc)
        finally:
            if texture_path is not None:
                try:
                    texture_path.unlink(missing_ok=True)
                except OSError as exc:
                    self._append_log(
                        job_id, f"Could not remove temporary texture file: {exc}"
                    )

    def get(self, job_id: str) -> dict[str, Any]:
        with self._lock:
            job = self._jobs.get(job_id)
            if job is None:
                raise ValueError("Job not found.")
            return {
                "id": job["id"],
                "kind": job["kind"],
                "assetKey": job["assetKey"],
                "status": job["status"],
                "logs": list(job["logs"]),
                "result": job["result"],
                "patch": (
                    {
                        "token": job["patch"]["token"],
                        "assetKey": job["patch"]["assetKey"],
                        "assetId": job["patch"]["assetId"],
                        "textureAssetId": job["patch"]["textureAssetId"],
                        "diff": job["patch"]["diff"],
                        "note": job["patch"]["note"],
                    }
                    if job["patch"]
                    else None
                ),
                "error": job["error"],
            }

    def apply(self, job_id: str, token: str) -> None:
        with self._lock:
            job = self._jobs.get(job_id)
            if job is None or job["status"] != "completed" or not job["patch"]:
                raise ValueError("No reviewable upload patch is available.")
            if not secrets.compare_digest(job["patch"]["token"], token):
                raise ValueError("Patch confirmation token is invalid.")
            patch = job["patch"]
        apply_upload_patch(patch)
        with self._lock:
            self._jobs[job_id]["patch"] = None
            self._jobs[job_id]["patchApplied"] = True


def model_file(asset_key: str) -> Path:
    asset = get_asset(asset_key)
    relative = asset.get("glb")
    if not relative:
        raise FileNotFoundError(f"No local GLB is registered for {asset_key}.")
    path = (ROOT / relative).resolve()
    try:
        path.relative_to(ASSET_ROOT.resolve())
    except ValueError as exc:
        raise ValueError("The model file is outside the asset folder.") from exc
    if not path.is_file():
        raise FileNotFoundError(f"Model file not found for {asset_key}.")
    return path


def frontend_dependency_path(relative_path: str) -> Path:
    relative = Path(relative_path)
    if relative.is_absolute() or ".." in relative.parts or not relative.parts:
        raise ValueError("Frontend dependency is not allowlisted.")
    if relative.parts[0] != "three":
        raise ValueError("Only the Three.js package is served to the browser.")
    path = (
        ROOT / "web-apps" / "asset-workbench" / "node_modules" / relative
    ).resolve()
    dependency_root = (
        ROOT / "web-apps" / "asset-workbench" / "node_modules" / "three"
    ).resolve()
    try:
        path.relative_to(dependency_root)
    except ValueError as exc:
        raise ValueError("Frontend dependency is outside the approved package.") from exc
    if not path.is_file():
        raise FileNotFoundError(
            "Three.js is not installed yet. Run npm install in web-apps/asset-workbench."
        )
    return path


def app_root() -> Path:
    return Path(__file__).resolve().parent


def project_summary(
    inventory: list[dict[str, Any]] | None = None,
) -> dict[str, int]:
    if inventory is None:
        inventory = read_inventory()
    return {
        "total": len(inventory),
        "done": sum(asset["status"] == "Done" for asset in inventory),
        "pending": sum(asset["status"] != "Done" for asset in inventory),
        "withGlb": sum(asset["glb"] is not None for asset in inventory),
        "weapons": sum(asset["kind"] == "Weapon" for asset in inventory),
        "props": sum(asset["kind"] == "Prop" for asset in inventory),
    }


def load_json_body(raw_body: bytes) -> dict[str, Any]:
    try:
        decoded = json.loads(raw_body.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError("Request body must be valid JSON.") from exc
    if not isinstance(decoded, dict):
        raise ValueError("Request body must be a JSON object.")
    return decoded
