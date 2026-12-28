import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(
    0,
    str(Path(__file__).resolve().parents[3] / "tools" / "roblox-asset-uploader"),
)

import export_runner
import upload_asset


class InventoryTests(unittest.TestCase):
    def test_inventory_reads_weapon_statuses_and_existing_glbs(self):
        inventory = {asset["key"]: asset for asset in export_runner.read_inventory()}

        self.assertEqual(inventory["BlockPistol"]["status"], "Done")
        self.assertEqual(inventory["HeavySniper"]["status"], "Done")
        self.assertEqual(inventory["FrontierRifle"]["status"], "Pending")
        self.assertEqual(inventory["BlockShotgun"]["kind"], "Weapon")
        self.assertTrue(inventory["BlockShotgun"]["twoHanded"])
        self.assertFalse(inventory["BlockPistol"]["twoHanded"])
        self.assertTrue(inventory["FrontierRifle"]["twoHanded"])
        self.assertTrue(inventory["DoubleBarrel12"]["twoHanded"])
        self.assertTrue(inventory["BlockPistol"]["glb"].endswith("BlockPistol.glb"))
        self.assertIsNone(inventory["ServicePistol9mm"]["glb"])
        self.assertEqual(inventory["ServicePistol9mm"]["kind"], "Weapon")
        self.assertEqual(inventory["Mag_Light_Pistol45_12"]["kind"], "Prop")
        self.assertEqual(inventory["Bandage"]["kind"], "Prop")
        self.assertIn("Mag_Light_Pistol45_12", inventory)
        self.assertIn("SimatupangGlassTower", inventory)
        self.assertNotIn("StalkerHound", inventory)
        self.assertNotIn("BanditDuelist_Outfit", inventory)
        self.assertGreater(len(inventory), 60)

    def test_request_specs_cover_all_models_without_handles_on_props(self):
        assets = {asset["key"]: asset for asset in export_runner.read_inventory()}
        pistol_spec = export_runner.model_request_spec(assets["BlockPistol"])
        rifle_spec = export_runner.model_request_spec(assets["BlockShotgun"])
        prop_spec = export_runner.model_request_spec(assets["Bandage"])

        self.assertIn("Bounds terukur X x Y x Z: `(0.38, 1.42, 1.822)` studs.", pistol_spec)
        self.assertIn("Titik `Handle` utama", pistol_spec)
        self.assertNotIn("SecondHandle", pistol_spec)
        self.assertIn("SecondHandle", rifle_spec)
        self.assertNotIn("Handle", prop_spec)

        with tempfile.TemporaryDirectory() as temp_dir:
            with patch.object(export_runner, "MODEL_SPEC_ROOT", Path(temp_dir)):
                preserved = Path(temp_dir) / "BlockPistol.md"
                preserved.write_text("custom request\n", encoding="utf-8")
                result = export_runner.generate_model_request_specs()
                self.assertEqual(result["total"], len(assets))
                self.assertEqual(len(result["created"]) + len(result["existing"]), len(assets))
                self.assertEqual(preserved.read_text(encoding="utf-8"), "custom request\n")
                self.assertTrue((Path(temp_dir) / "Bandage.md").is_file())
                self.assertFalse((Path(temp_dir) / "StalkerHound.md").exists())

    def test_request_specs_include_model_specific_production_detail(self):
        assets = {asset["key"]: asset for asset in export_runner.read_inventory()}
        pistol_spec = export_runner.model_request_spec(assets["BlockPistol"])
        carbine_spec = export_runner.model_request_spec(assets["LightCarbine9mm"])
        magazine_spec = export_runner.model_request_spec(assets["Mag_Light_SMG9_28"])
        house_spec = export_runner.model_request_spec(assets["KampungHouse_Breached"])

        self.assertIn("1,560 triangles", pistol_spec)
        self.assertIn("Offset mesh terhadap `Handle`", pistol_spec)
        self.assertIn("stock pendek", carbine_spec.lower())
        self.assertIn("magasin lepas", carbine_spec.lower())
        self.assertIn("SecondHandle", carbine_spec)
        self.assertIn("28 butir", magazine_spec.lower())
        self.assertIn("magwell", magazine_spec.lower())
        self.assertIn("dua lantai", house_spec.lower())
        self.assertIn("empat arah", house_spec.lower())

    def test_every_inventory_spec_has_specific_detail_and_correct_grip_fields(self):
        for asset in export_runner.read_inventory():
            with self.subTest(asset=asset["key"]):
                spec = export_runner.model_request_spec(asset)
                self.assertIn("## 1. Fungsi dan batas desain", spec)
                self.assertIn("## 7. Blender, export, dan QA", spec)
                self.assertGreaterEqual(len(export_runner._spec_design_details(asset)), 2)
                if asset["kind"] == "Weapon":
                    self.assertIn("Titik `Handle` utama", spec)
                    self.assertEqual("SecondHandle" in spec, asset["twoHanded"])
                else:
                    self.assertNotIn("Handle", spec)

    def test_unprofiled_asset_still_gets_a_source_based_spec(self):
        asset = {
            "key": "FutureUtilityProp",
            "kind": "Prop",
            "category": "Future utility assets",
            "status": "Pending",
            "glb": None,
            "targetPath": "assets\\blender\\PropsAndWorld\\FutureUtilityProp.glb",
            "description": "A source-listed utility prop with an unapproved design.",
            "metrics": {},
            "source_keys": ["FutureUtilityProp"],
        }

        spec = export_runner.model_request_spec(asset)

        self.assertIn("A source-listed utility prop", spec)
        self.assertIn("profil desain khusus belum tersedia", spec.lower())

    def test_exporter_paths_are_limited_to_firearms_folder(self):
        scripts = {script["name"] for script in export_runner.list_export_scripts()}
        self.assertIn("build_firearms_p0.py", scripts)
        with self.assertRaises(ValueError):
            export_runner._resolve_export_script("..\\upload_asset.py")
        with self.assertRaises(ValueError):
            export_runner.frontend_dependency_path("three/../../outside.js")


class FileIntakeTests(unittest.TestCase):
    def setUp(self):
        self.temp_dir = tempfile.TemporaryDirectory()
        self.root = Path(self.temp_dir.name)
        self.asset_root = self.root / "assets"
        self.asset_root.mkdir()
        self.firearms = self.asset_root / "Firearms"
        self.firearms.mkdir()
        self.project_root_patch = patch.object(export_runner, "ROOT", self.root)
        self.asset_root_patch = patch.object(export_runner, "ASSET_ROOT", self.asset_root)
        self.root_patch = patch.object(export_runner, "FIREARM_EXPORT_ROOT", self.firearms)
        self.asset_patch = patch.object(
            export_runner,
            "get_asset",
            return_value={"key": "FrontierRifle", "kind": "Weapon", "glb": None},
        )
        self.asset_root_patch.start()
        self.project_root_patch.start()
        self.root_patch.start()
        self.asset_patch.start()

    def tearDown(self):
        self.asset_patch.stop()
        self.root_patch.stop()
        self.asset_root_patch.stop()
        self.project_root_patch.stop()
        self.temp_dir.cleanup()

    def test_save_export_script_validates_name_syntax_and_no_overwrite(self):
        saved = export_runner.save_export_script(
            "build_FrontierRifle.py", "import bpy\n"
        )
        script = self.firearms / saved["name"]
        self.assertEqual(script.read_text(encoding="utf-8"), "import bpy\n")

        with self.assertRaises(FileExistsError):
            export_runner.save_export_script("build_FrontierRifle.py", "pass\n")
        with self.assertRaises(ValueError):
            export_runner.save_export_script("../outside.py", "pass\n")
        with self.assertRaisesRegex(ValueError, "syntax error"):
            export_runner.save_export_script("build_Broken.py", "def unfinished(:\n")

    @staticmethod
    def valid_glb():
        json_chunk = json.dumps({"asset": {"version": "2.0"}}).encode("utf-8")
        json_chunk += b" " * (-len(json_chunk) % 4)
        total_length = 12 + 8 + len(json_chunk)
        return (
            struct.pack("<4sII", b"glTF", 2, total_length)
            + struct.pack("<II", len(json_chunk), 0x4E4F534A)
            + json_chunk
        )

    def test_import_glb_validates_format_and_requires_overwrite_confirmation(self):
        content = self.valid_glb()
        result = export_runner.import_glb("FrontierRifle", content, overwrite=False)
        destination = self.firearms / "FrontierRifle.glb"
        self.assertEqual(result["filename"], destination.name)
        self.assertEqual(destination.read_bytes(), content)

        with self.assertRaises(FileExistsError):
            export_runner.import_glb("FrontierRifle", content, overwrite=False)

        replacement = content[:-1] + b"\n"
        export_runner.import_glb("FrontierRifle", replacement, overwrite=True)
        self.assertEqual(destination.read_bytes(), replacement)

        with self.assertRaisesRegex(ValueError, "binary glTF 2.0"):
            invalid_header = b"nope" + struct.pack("<II", 2, 20) + b"\0" * 8
            export_runner.import_glb(
                "FrontierRifle", invalid_header, overwrite=True
            )

    def test_texture_payload_requires_matching_png_or_jpeg_signature(self):
        self.assertEqual(
            export_runner.texture_file_suffix("image/png", b"\x89PNG\r\n\x1a\nimage"),
            ".png",
        )
        self.assertEqual(
            export_runner.texture_file_suffix("image/jpeg", b"\xff\xd8\xffimage"),
            ".jpg",
        )
        with self.assertRaises(ValueError):
            export_runner.texture_file_suffix("image/png", b"not an image")
        self.assertEqual(
            upload_asset.detect_mime_and_type("surface.jpg"),
            ("image/jpeg", "Decal"),
        )

    def test_run_upload_submits_albedo_and_model_as_one_workflow(self):
        model = self.root / "FrontierRifle.glb"
        model.write_bytes(b"glTF model")
        texture = self.root / "FrontierRifle_Albedo.png"
        texture.write_bytes(b"\x89PNG\r\n\x1a\ntexture")
        uploader = self.root / "upload_asset.py"
        uploader.write_text("# test stub\n", encoding="utf-8")
        calls = []

        def fake_run_process(command, _on_log):
            calls.append(command)
            asset_id = "123456789" if len(calls) == 1 else "987654321"
            return [f"UPLOAD_SUCCESS | assetId={asset_id}"]

        with (
            patch.object(export_runner, "get_asset", return_value={"key": "FrontierRifle", "kind": "Weapon"}),
            patch.object(export_runner, "model_file", return_value=model),
            patch.object(export_runner, "UPLOAD_SCRIPT", uploader),
            patch.object(export_runner, "_run_process", side_effect=fake_run_process),
        ):
            result = export_runner.run_upload("FrontierRifle", lambda _line: None, texture)

        self.assertEqual(result["textureAssetId"], "123456789")
        self.assertEqual(result["assetId"], "987654321")
        self.assertEqual(len(calls), 2)
        self.assertIn("--type", calls[0])
        self.assertEqual(calls[0][calls[0].index("--type") + 1], "Decal")
        self.assertNotIn("--type", calls[1])


class PatchTests(unittest.TestCase):
    def setUp(self):
        self.temp_dir = tempfile.TemporaryDirectory()
        self.directory = Path(self.temp_dir.name)
        self.asset_list = self.directory / "ASSET_PRODUCTION_LIST.md"
        self.registry = self.directory / "WeaponAssets.luau"
        asset_list_text = "\n".join(
            [
                "# Asset list",
                "## BAGIAN 1: DAFTAR 3D MODEL",
                "### 1.1 Senjata (Weapons)",
                "| Status | Prio | Nama Aset / Key | Catatan |",
                "| --- | --- | --- | --- |",
                "| `[ ]` | P1 | `FrontierRifle` | Custom mesh pending. |",
                "| `[ ]` | P2 | `OtherRifle` | Keep this row unchanged. |",
                "| `[ ] Proposal` | Light | `AmmoPack_Light` and `AmmoPack_Shell` | Shared pickup. |",
                "### 1.2 Monster",
                "| `[ ]` | P3 | `StalkerHound` | Mutant. |",
                "",
            ]
        )
        self.asset_list.write_bytes(
            asset_list_text.replace("\n", "\r\n").encode("utf-8")
        )
        self.registry.write_text(
            "-- Registry\n"
            "-- Batch 1: P0 Firearms + 1K 4-Map PBR Family (Firearms)\n"
            "\tBlockPistol = 123,\n"
            "})\n"
            "return WeaponAssets\n",
            encoding="utf-8",
        )
        self.asset_list_patch = patch.object(
            export_runner, "ASSET_LIST_PATH", self.asset_list
        )
        self.registry_patch = patch.object(
            export_runner, "WEAPON_ASSETS_PATH", self.registry
        )
        self.asset_list_patch.start()
        self.registry_patch.start()

    def tearDown(self):
        self.asset_list_patch.stop()
        self.registry_patch.stop()
        self.temp_dir.cleanup()

    def test_patch_preview_changes_only_selected_asset_and_apply_writes_it(self):
        patch_data = export_runner.build_upload_patch("FrontierRifle", "987654321")

        self.assertIn("FrontierRifle = 987654321,", patch_data["diff"])
        self.assertIn("AssetId: 987654321", patch_data["diff"])
        self.assertIn(
            "| `[ ]` | P2 | `OtherRifle` | Keep this row unchanged. |",
            patch_data["files"]["ASSET_PRODUCTION_LIST.md"]["new"],
        )

        export_runner.apply_upload_patch(patch_data)
        registry = self.registry.read_text(encoding="utf-8")
        asset_list = self.asset_list.read_text(encoding="utf-8")
        self.assertIn("FrontierRifle = 987654321,", registry)
        self.assertIn("| `[x]` | Done | `FrontierRifle`", asset_list)
        self.assertIn("`OtherRifle` | Keep this row unchanged.", asset_list)
        raw_asset_list = self.asset_list.read_bytes()
        self.assertIn(b"\r\n", raw_asset_list)
        self.assertNotIn(b"\n", raw_asset_list.replace(b"\r\n", b""))

    def test_patch_adds_model_and_albedo_registry_ids(self):
        patch_data = export_runner.build_upload_patch(
            "FrontierRifle", "987654321", "123456789"
        )
        registry_patch = patch_data["files"]["src/shared/WeaponAssets.luau"]["new"]
        self.assertIn("FrontierRifle = 987654321,", registry_patch)
        self.assertIn("FrontierRifle_AlbedoDecal = 123456789,", registry_patch)
        self.assertIn("AlbedoAssetId: 123456789", patch_data["diff"])
        self.assertEqual(patch_data["textureAssetId"], "123456789")

    def test_grouped_model_row_is_not_marked_done_for_one_upload(self):
        patch_data = export_runner.build_upload_patch("AmmoPack_Light", "123456789")

        self.assertIn(
            "The asset list row groups several model keys.",
            patch_data["note"],
        )
        self.assertNotIn("ASSET_PRODUCTION_LIST.md", patch_data["files"])

    def test_patch_refuses_invalid_asset_ids_and_stale_files(self):
        with self.assertRaises(ValueError):
            export_runner.build_upload_patch("FrontierRifle", "id-123")

        patch_data = export_runner.build_upload_patch("FrontierRifle", "987654321")
        self.registry.write_text(
            self.registry.read_text(encoding="utf-8") + "-- changed after preview\n",
            encoding="utf-8",
        )
        with self.assertRaises(ValueError):
            export_runner.apply_upload_patch(patch_data)


if __name__ == "__main__":
    unittest.main()
