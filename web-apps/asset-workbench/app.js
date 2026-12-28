import * as THREE from "three";
import { OrbitControls } from "three/addons/controls/OrbitControls.js";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";

const elements = {
  applyButton: document.querySelector("#apply-patch-button"),
  applyDialog: document.querySelector("#apply-dialog"),
  assetCount: document.querySelector("#inventory-count"),
  canvas: document.querySelector("#model-canvas"),
  chooseExporterButton: document.querySelector("#choose-exporter-button"),
  chooseGlbButton: document.querySelector("#choose-glb-button"),
  chooseTexturesButton: document.querySelector("#choose-textures-button"),
  confirmApplyButton: document.querySelector("#confirm-apply-button"),
  confirmImportButton: document.querySelector("#confirm-import-button"),
  exportButton: document.querySelector("#export-button"),
  exportHelp: document.querySelector("#export-help"),
  generateSpecsButton: document.querySelector("#generate-specs-button"),
  exporterFile: document.querySelector("#exporter-file"),
  exporterFileName: document.querySelector("#exporter-file-name"),
  exporterSource: document.querySelector("#exporter-source"),
  exportScript: document.querySelector("#export-script"),
  importConfirmCopy: document.querySelector("#import-confirm-copy"),
  importDialog: document.querySelector("#import-dialog"),
  importGlbButton: document.querySelector("#import-glb-button"),
  localGlbFile: document.querySelector("#local-glb-file"),
  filterButtons: [...document.querySelectorAll(".filter-button")],
  inventoryList: document.querySelector("#inventory-list"),
  inventoryState: document.querySelector("#inventory-state"),
  jobStatus: document.querySelector("#job-status"),
  jobStatusText: document.querySelector("#job-status-text"),
  logCount: document.querySelector("#log-count"),
  metaFile: document.querySelector("#meta-file"),
  metaKey: document.querySelector("#meta-key"),
  metaStatus: document.querySelector("#meta-status"),
  modelSearch: document.querySelector("#model-search"),
  newExporterName: document.querySelector("#new-exporter-name"),
  patchDiff: document.querySelector("#patch-diff"),
  patchNote: document.querySelector("#patch-note"),
  patchPanel: document.querySelector("#patch-panel"),
  patchSummary: document.querySelector("#patch-summary"),
  pageError: document.querySelector("#page-error"),
  previewStatus: document.querySelector("#preview-status"),
  previewTitle: document.querySelector("#preview-title"),
  specStatus: document.querySelector("#spec-status"),
  processLog: document.querySelector("#process-log"),
  refreshButton: document.querySelector("#refresh-button"),
  saveExporterButton: document.querySelector("#save-exporter-button"),
  summaryDone: document.querySelector("#summary-done"),
  summaryGlb: document.querySelector("#summary-glb"),
  summaryPending: document.querySelector("#summary-pending"),
  summaryTotal: document.querySelector("#summary-total"),
  uploadButton: document.querySelector("#upload-button"),
  applyTextureButton: document.querySelector("#apply-texture-button"),
  textureChannel: document.querySelector("#texture-channel"),
  textureFileSelect: document.querySelector("#texture-file-select"),
  textureFiles: document.querySelector("#texture-files"),
  textureGallery: document.querySelector("#texture-gallery"),
  textureHelp: document.querySelector("#texture-help"),
  viewerFilename: document.querySelector("#viewer-filename"),
  viewerFrame: document.querySelector("#viewer-frame"),
  viewerState: document.querySelector("#viewer-state"),
};

const state = {
  assets: [],
  scripts: [],
  selectedKey: null,
  activeFilter: "all",
  currentJob: null,
  startingJob: false,
  patchToken: null,
  lastUploadJob: null,
  currentJobForPatch: null,
  previewFile: null,
  previewReady: false,
  loadToken: 0,
  importing: false,
  scriptNameTouched: false,
  externalTextures: new Map(),
  appliedTextures: new Map(),
  renderer: null,
  scene: null,
  camera: null,
  controls: null,
  loadedModel: null,
};

const loader = new GLTFLoader();

function showPageError(message) {
  elements.pageError.textContent = message;
  elements.pageError.hidden = false;
}

function clearPageError() {
  elements.pageError.textContent = "";
  elements.pageError.hidden = true;
}

async function requestJson(path, options = {}) {
  const response = await fetch(path, {
    cache: "no-store",
    headers: { "Content-Type": "application/json" },
    ...options,
  });
  let payload;
  try {
    payload = await response.json();
  } catch {
    throw new Error(`The local app returned an unreadable response (${response.status}).`);
  }
  if (!response.ok) {
    throw new Error(payload.error || `Request failed (${response.status}).`);
  }
  return payload;
}

function setLoadingInventory() {
  elements.inventoryState.textContent = "Reading production list";
  elements.inventoryList.replaceChildren();
  for (let index = 0; index < 5; index += 1) {
    const row = document.createElement("li");
    row.className = "skeleton-row";
    row.setAttribute("aria-hidden", "true");
    elements.inventoryList.append(row);
  }
}

function updateSummary(summary) {
  elements.summaryTotal.textContent = String(summary.total);
  elements.summaryDone.textContent = String(summary.done);
  elements.summaryPending.textContent = String(summary.pending);
  elements.summaryGlb.textContent = String(summary.withGlb);
}

function filteredAssets() {
  const query = elements.modelSearch.value.trim().toLowerCase();
  return state.assets.filter((asset) => {
    const matchesQuery =
      !query ||
      asset.key.toLowerCase().includes(query) ||
      asset.category.toLowerCase().includes(query) ||
      asset.status.toLowerCase().includes(query);
    const matchesFilter =
      state.activeFilter === "all" ||
      (state.activeFilter === "weapons" && asset.kind === "Weapon") ||
      (state.activeFilter === "props" && asset.kind === "Prop") ||
      (state.activeFilter === "ready" && Boolean(asset.glb)) ||
      (state.activeFilter === "missing" && !asset.glb);
    return matchesQuery && matchesFilter;
  });
}

function renderInventory() {
  const assets = filteredAssets();
  elements.inventoryList.replaceChildren();
  elements.assetCount.textContent = String(assets.length);

  if (assets.length === 0) {
    elements.inventoryState.textContent = state.assets.length
      ? "No models match these filters."
      : "No weapon or prop model rows were found.";
    return;
  }

  elements.inventoryState.textContent = "";
  for (const asset of assets) {
    const item = document.createElement("li");
    const button = document.createElement("button");
    button.className = "inventory-row";
    button.type = "button";
    button.dataset.key = asset.key;
    button.setAttribute("aria-current", String(asset.key === state.selectedKey));

    const name = document.createElement("span");
    name.className = "inventory-name";
    const key = document.createElement("span");
    key.className = "inventory-key";
    key.textContent = asset.key;
    const category = document.createElement("span");
    category.className = "inventory-category";
    category.textContent = asset.category;
    name.append(key, category);

    const status = document.createElement("span");
    status.className = "inventory-state-badge";
    status.dataset.state = asset.status;
    status.textContent = asset.status;
    button.append(name, status);
    item.append(button);
    elements.inventoryList.append(item);
  }
}

function setViewerMessage(title, detail, stateName = "Waiting") {
  elements.viewerState.replaceChildren();
  const marker = document.createElement("div");
  marker.className = "viewer-state-mark";
  marker.setAttribute("aria-hidden", "true");
  marker.textContent = "GLB";
  const heading = document.createElement("strong");
  heading.textContent = title;
  const description = document.createElement("span");
  description.textContent = detail;
  elements.viewerState.append(marker, heading, description);
  elements.viewerState.hidden = false;
  elements.previewStatus.textContent = stateName;
}

function removeLoadedModel() {
  if (state.loadedModel && state.scene) {
    state.scene.remove(state.loadedModel);
    removeModelResources(state.loadedModel);
  }
  state.appliedTextures.clear();
  state.loadedModel = null;
  renderTextureGallery(null);
}

function addTextureCard(title, detail, imageSource) {
  const card = document.createElement("article");
  card.className = "texture-card";
  const thumbnail = document.createElement("canvas");
  thumbnail.className = "texture-thumb";
  thumbnail.width = 128;
  thumbnail.height = 128;
  thumbnail.setAttribute("aria-label", `${title} texture thumbnail`);
  const context = thumbnail.getContext("2d");
  if (context && imageSource) {
    const imageWidth = imageSource.width || imageSource.naturalWidth || 1;
    const imageHeight = imageSource.height || imageSource.naturalHeight || 1;
    const scale = Math.min(120 / imageWidth, 120 / imageHeight);
    const width = Math.max(1, Math.round(imageWidth * scale));
    const height = Math.max(1, Math.round(imageHeight * scale));
    try {
      context.drawImage(imageSource, (128 - width) / 2, (128 - height) / 2, width, height);
    } catch {
      context.fillStyle = "#343b3e";
      context.fillRect(0, 0, 128, 128);
    }
  }
  const copy = document.createElement("div");
  copy.className = "texture-card-copy";
  const titleNode = document.createElement("span");
  titleNode.className = "texture-card-title";
  titleNode.textContent = title;
  const detailNode = document.createElement("span");
  detailNode.className = "texture-card-detail";
  detailNode.textContent = detail;
  copy.append(titleNode, detailNode);
  card.append(thumbnail, copy);
  elements.textureGallery.append(card);
}

function renderTextureGallery(model) {
  elements.textureGallery.replaceChildren();
  let count = 0;
  const channels = [
    ["map", "Base color"],
    ["normalMap", "Normal"],
    ["roughnessMap", "Roughness"],
    ["metalnessMap", "Metalness"],
    ["emissiveMap", "Emissive"],
    ["aoMap", "Ambient occlusion"],
  ];

  if (model) {
    model.traverse((node) => {
      if (!node.isMesh) return;
      const materials = Array.isArray(node.material) ? node.material : [node.material];
      for (const material of materials) {
        for (const [property, label] of channels) {
          const texture = material[property];
          const image = texture?.image || texture?.source?.data;
          if (!image) continue;
          const materialName = material.name || node.name || "Material";
          addTextureCard(`${materialName} · ${label}`, `${image.width || image.naturalWidth || 0} × ${image.height || image.naturalHeight || 0}`, image);
          count += 1;
        }
      }
    });
  }

  for (const textureFile of state.externalTextures.values()) {
    const fileCard = document.createElement("article");
    fileCard.className = "texture-card";
    const thumbnail = document.createElement("canvas");
    thumbnail.className = "texture-thumb";
    thumbnail.width = 128;
    thumbnail.height = 128;
    thumbnail.setAttribute("aria-label", `${textureFile.file.name} texture thumbnail`);
    const copy = document.createElement("div");
    copy.className = "texture-card-copy";
    const title = document.createElement("span");
    title.className = "texture-card-title";
    title.textContent = textureFile.file.name;
    const detail = document.createElement("span");
    detail.className = "texture-card-detail";
    detail.textContent = "Local image";
    copy.append(title, detail);
    fileCard.append(thumbnail, copy);
    elements.textureGallery.append(fileCard);
    const image = new Image();
    image.onload = () => {
      if (!fileCard.isConnected) return;
      detail.textContent = `${image.naturalWidth} × ${image.naturalHeight} · Local file`;
      const context = thumbnail.getContext("2d");
      if (!context) return;
      const scale = Math.min(120 / image.naturalWidth, 120 / image.naturalHeight);
      const width = Math.max(1, Math.round(image.naturalWidth * scale));
      const height = Math.max(1, Math.round(image.naturalHeight * scale));
      context.drawImage(image, (128 - width) / 2, (128 - height) / 2, width, height);
    };
    image.src = textureFile.url;
    count += 1;
  }

  if (count === 0) {
    const empty = document.createElement("p");
    empty.className = "texture-empty";
    empty.textContent = "No texture maps loaded.";
    elements.textureGallery.append(empty);
  }
  elements.applyTextureButton.disabled = !state.loadedModel || state.externalTextures.size === 0;
}

function applyLocalTexture() {
  const textureFile = state.externalTextures.get(elements.textureFileSelect.value);
  if (!textureFile || !state.loadedModel) {
    elements.textureHelp.textContent = "Load a GLB and choose a local image first.";
    return;
  }

  const property = elements.textureChannel.value;
  const textureLoader = new THREE.TextureLoader();
  const loadToken = state.loadToken;
  textureLoader.load(
    textureFile.url,
    (texture) => {
      if (!state.loadedModel || loadToken !== state.loadToken) {
        texture.dispose();
        return;
      }
      texture.flipY = false;
      texture.colorSpace =
        property === "map" || property === "emissiveMap"
          ? THREE.SRGBColorSpace
          : THREE.NoColorSpace;
      texture.needsUpdate = true;
      state.loadedModel.traverse((node) => {
        if (!node.isMesh) return;
        const materials = Array.isArray(node.material) ? node.material : [node.material];
        for (const material of materials) {
          material[property] = texture;
          if (property === "map") material.color.set("#ffffff");
          if (property === "emissiveMap") material.emissive.set("#ffffff");
          material.needsUpdate = true;
        }
      });
      const previous = state.appliedTextures.get(property);
      if (previous && previous !== texture) previous.dispose();
      state.appliedTextures.set(property, texture);
      renderTextureGallery(state.loadedModel);
      elements.textureHelp.textContent = `${textureFile.file.name} applied as ${elements.textureChannel.selectedOptions[0].textContent} to this preview only.`;
    },
    undefined,
    () => {
      elements.textureHelp.textContent = "The selected image could not be loaded.";
    },
  );
}

function initializeViewer() {
  try {
    state.renderer = new THREE.WebGLRenderer({
      canvas: elements.canvas,
      antialias: true,
      alpha: false,
    });
  } catch {
    setViewerMessage("3D preview is unavailable", "This browser could not start WebGL.", "Unavailable");
    return;
  }

  state.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  state.renderer.outputColorSpace = THREE.SRGBColorSpace;
  state.renderer.toneMapping = THREE.ACESFilmicToneMapping;
  state.renderer.toneMappingExposure = 1.15;
  state.scene = new THREE.Scene();
  state.scene.background = new THREE.Color("#171b1d");
  state.camera = new THREE.PerspectiveCamera(42, 1, 0.01, 1000);
  state.camera.position.set(3.2, 2.2, 4.6);
  state.controls = new OrbitControls(state.camera, state.renderer.domElement);
  state.controls.enableDamping = true;
  state.controls.dampingFactor = 0.07;
  state.controls.enablePan = true;
  state.controls.target.set(0, 0, 0);

  state.scene.add(new THREE.HemisphereLight(0xd8d9d3, 0x343b3e, 2.2));
  const keyLight = new THREE.DirectionalLight(0xffe6cc, 2.5);
  keyLight.position.set(4, 6, 5);
  state.scene.add(keyLight);
  const fillLight = new THREE.DirectionalLight(0xb7c9d4, 1.1);
  fillLight.position.set(-5, 2, -3);
  state.scene.add(fillLight);

  const resizeObserver = new ResizeObserver(() => {
    const bounds = elements.viewerFrame.getBoundingClientRect();
    if (!bounds.width || !bounds.height || !state.renderer) return;
    const canvasHeight = bounds.height - 36;
    state.renderer.setSize(bounds.width, canvasHeight, false);
    state.camera.aspect = bounds.width / canvasHeight;
    state.camera.updateProjectionMatrix();
  });
  resizeObserver.observe(elements.viewerFrame);

  function draw() {
    state.controls.update();
    state.renderer.render(state.scene, state.camera);
    requestAnimationFrame(draw);
  }
  draw();
}

function frameModel(model) {
  const bounds = new THREE.Box3().setFromObject(model);
  const size = bounds.getSize(new THREE.Vector3());
  const center = bounds.getCenter(new THREE.Vector3());
  const largest = Math.max(size.x, size.y, size.z, 0.1);
  const sphere = bounds.getBoundingSphere(new THREE.Sphere());
  state.controls.target.copy(center);
  state.camera.near = Math.max(largest / 1000, 0.001);
  state.camera.far = Math.max(largest * 100, 100);
  state.camera.position.copy(center).add(new THREE.Vector3(largest * 0.7, largest * 0.45, largest * 1.7));
  state.camera.updateProjectionMatrix();
  state.controls.minDistance = Math.max(sphere.radius * 0.35, 0.08);
  state.controls.maxDistance = Math.max(sphere.radius * 12, 4);
  state.controls.update();
}

function selectExporter(assetKey) {
  if (!state.scripts.length) {
    elements.exportScript.replaceChildren();
    const option = document.createElement("option");
    option.textContent = "No exporter scripts found";
    elements.exportScript.append(option);
    elements.exportScript.disabled = true;
    return;
  }

  const preferred =
    assetKey === "HeavySniper"
      ? "build_heavy_sniper.py"
      : ["BlockPistol", "BlockShotgun", "BlockSMG"].includes(assetKey)
        ? "build_firearms_p0.py"
        : state.scripts[0].name;
  elements.exportScript.replaceChildren();
  for (const script of state.scripts) {
    const option = document.createElement("option");
    option.value = script.name;
    option.textContent = `${script.label} · ${script.name}`;
    elements.exportScript.append(option);
  }
  elements.exportScript.value = state.scripts.some((script) => script.name === preferred)
    ? preferred
    : state.scripts[0].name;
  elements.exportScript.disabled = false;
}

function updateActionButtons() {
  const asset = state.assets.find((item) => item.key === state.selectedKey);
  const busy = Boolean(state.currentJob || state.importing || state.startingJob);
  elements.exportButton.disabled =
    !asset || !state.scripts.length || elements.exportScript.disabled || busy;
  elements.uploadButton.disabled = !asset?.glb || busy;
  const externalTexture = state.externalTextures.get(elements.textureFileSelect.value);
  elements.uploadButton.textContent =
    externalTexture || hasEmbeddedAlbedo()
      ? "Upload GLB + Albedo texture"
      : "Upload selected GLB";
  elements.importGlbButton.hidden = !state.previewFile;
  elements.importGlbButton.disabled = !asset || !state.previewReady || busy;
  elements.exportHelp.textContent = asset
    ? "Exporter output must create this asset key as a GLB."
    : "Select a model and an exporter script.";
}

function updateMetadata(asset) {
  elements.previewTitle.textContent = asset.key;
  elements.metaKey.textContent = asset.key;
  elements.metaStatus.textContent = `${asset.kind} · ${asset.status}${asset.priority ? ` · ${asset.priority}` : ""}`;
  elements.metaFile.textContent = asset.glb || "No local GLB found";
  elements.viewerFilename.textContent = asset.glb ? asset.glb.split(/[\\/]/).pop() : "No local GLB";
  elements.previewStatus.textContent = asset.glb ? "Local file" : "No GLB";
  selectExporter(asset.key);
  updateActionButtons();
}

function loadModel(asset) {
  state.loadToken += 1;
  state.previewFile = null;
  state.previewReady = false;
  elements.localGlbFile.value = "";
  removeLoadedModel();
  updateMetadata(asset);
  renderInventory();
  updateActionButtons();
  if (!state.renderer || !state.scene) {
    setViewerMessage("3D preview is unavailable", "This browser could not start WebGL.", "Unavailable");
    return;
  }
  if (!asset.glb) {
    elements.canvas.hidden = true;
    setViewerMessage("No local GLB found", "Export this model or add its GLB under assets/blender.", "No GLB");
    return;
  }

  elements.canvas.hidden = false;
  setViewerMessage("Loading model", "Reading the local GLB file.", "Loading");
  const loadToken = state.loadToken;
  loader.load(
    `/api/models/${encodeURIComponent(asset.key)}`,
    (gltf) => {
      if (loadToken !== state.loadToken) {
        removeModelResources(gltf.scene);
        return;
      }
      state.loadedModel = gltf.scene;
      state.scene.add(state.loadedModel);
      frameModel(state.loadedModel);
      elements.viewerState.hidden = true;
      elements.previewStatus.textContent = "Preview ready";
      state.previewReady = true;
      renderTextureGallery(state.loadedModel);
    },
    undefined,
    () => {
      if (loadToken !== state.loadToken) return;
      setViewerMessage("Could not load this GLB", "Check that the local file is valid and try again.", "Error");
    },
  );
}

function removeModelResources(model) {
  const textures = new Set();
  model.traverse((node) => {
    if (!node.isMesh) return;
    node.geometry.dispose();
    const materials = Array.isArray(node.material) ? node.material : [node.material];
    for (const material of materials) {
      for (const channel of ["map", "normalMap", "roughnessMap", "metalnessMap", "emissiveMap", "aoMap"]) {
        if (material[channel]) textures.add(material[channel]);
      }
      material.dispose();
    }
  });
  for (const texture of textures) texture.dispose();
}

async function loadLocalGlbFile(file) {
  if (!file) return;
  state.previewFile = null;
  state.previewReady = false;
  updateActionButtons();
  if (!file.name.toLowerCase().endsWith(".glb")) {
    showPageError("Choose a binary glTF .glb file.");
    return;
  }
  if (file.size < 20 || file.size > 100 * 1024 * 1024) {
    showPageError("GLB files must be larger than 20 bytes and no larger than 100 MB.");
    return;
  }
  clearPageError();
  state.loadToken += 1;
  const loadToken = state.loadToken;
  state.previewFile = file;
  state.previewReady = false;
  removeLoadedModel();
  const asset = state.assets.find((item) => item.key === state.selectedKey);
  elements.previewTitle.textContent = file.name;
  elements.metaKey.textContent = asset?.key || "No asset selected";
  elements.metaStatus.textContent = asset ? `${asset.status} · Local preview` : "Local preview";
  elements.metaFile.textContent = file.name;
  elements.viewerFilename.textContent = file.name;
  elements.canvas.hidden = false;
  elements.importConfirmCopy.textContent = asset
    ? `This file will be copied to ${asset.targetPath}. If that file exists, it will be replaced.`
    : "Select a model from the production list before importing this file.";
  updateActionButtons();
  setViewerMessage("Loading selected GLB", "Reading the file from this computer.", "Loading");
  if (!state.renderer || !state.scene) {
    setViewerMessage("3D preview is unavailable", "This browser could not start WebGL.", "Unavailable");
    return;
  }

  try {
    const buffer = await file.arrayBuffer();
    if (loadToken !== state.loadToken) return;
    loader.parse(
      buffer,
      "",
      (gltf) => {
        if (loadToken !== state.loadToken) {
          removeModelResources(gltf.scene);
          return;
        }
        state.loadedModel = gltf.scene;
        state.scene.add(state.loadedModel);
        frameModel(state.loadedModel);
        elements.viewerState.hidden = true;
        elements.previewStatus.textContent = "Local file preview";
        state.previewReady = true;
        renderTextureGallery(state.loadedModel);
        updateActionButtons();
      },
      () => {
        if (loadToken !== state.loadToken) return;
        state.previewReady = false;
        setViewerMessage("Could not load this GLB", "Check that the file is a valid GLB 2.0 model.", "Error");
        updateActionButtons();
      },
    );
  } catch (error) {
    if (loadToken !== state.loadToken) return;
    state.previewReady = false;
    setViewerMessage("Could not read this GLB", error.message, "Error");
    updateActionButtons();
  }
}

function renderScripts(scripts) {
  state.scripts = scripts;
  const selected = state.assets.find((item) => item.key === state.selectedKey);
  if (selected) selectExporter(selected.key);
  updateActionButtons();
}

async function loadInventory() {
  clearPageError();
  setLoadingInventory();
  try {
    const payload = await requestJson("/api/assets");
    state.assets = payload.assets;
    renderScripts(payload.scripts);
    updateSummary(payload.summary);
    if (!state.assets.some((asset) => asset.key === state.selectedKey)) {
      state.selectedKey = state.assets[0]?.key || null;
    }
    renderInventory();
    const selected = state.assets.find((asset) => asset.key === state.selectedKey);
    if (selected) loadModel(selected);
    else setViewerMessage("No models found", "Add weapon or prop rows to the production list.", "Empty");
    updateActionButtons();
  } catch (error) {
    elements.inventoryList.replaceChildren();
    elements.inventoryState.textContent = "Could not read the production list.";
    showPageError(error.message);
  }
}

function setJobStatus(text, status = "") {
  elements.jobStatusText.textContent = text;
  elements.jobStatus.dataset.state = status;
}

function displayLogs(logs) {
  if (!logs.length) {
    elements.processLog.textContent = "Waiting for process output.";
    elements.logCount.textContent = "0 lines";
    return;
  }
  elements.processLog.textContent = logs.join("\n");
  elements.logCount.textContent = `${logs.length} ${logs.length === 1 ? "line" : "lines"}`;
  elements.processLog.scrollTop = elements.processLog.scrollHeight;
}

function hasEmbeddedAlbedo() {
  if (!state.loadedModel) return false;
  let found = false;
  state.loadedModel.traverse((node) => {
    if (found || !node.isMesh) return;
    const materials = Array.isArray(node.material) ? node.material : [node.material];
    found = materials.some((material) => Boolean(material.map?.image || material.map?.source?.data));
  });
  return found;
}

async function selectedUploadTexture() {
  const selected = state.externalTextures.get(elements.textureFileSelect.value);
  if (selected) {
    const fileName = selected.file.name.toLowerCase();
    const type =
      selected.file.type ||
      (fileName.endsWith(".png")
        ? "image/png"
        : fileName.endsWith(".jpg") || fileName.endsWith(".jpeg")
          ? "image/jpeg"
          : fileName.endsWith(".webp")
            ? "image/webp"
            : "");
    if (type === "image/webp") {
      if (selected.file.size > 16 * 1024 * 1024) {
        throw new Error("Upload texture must be 16 MB or smaller.");
      }
      const image = new Image();
      image.src = selected.url;
      try {
        await image.decode();
      } catch {
        throw new Error("Selected WebP texture could not be decoded.");
      }
      const canvas = document.createElement("canvas");
      canvas.width = image.naturalWidth;
      canvas.height = image.naturalHeight;
      const context = canvas.getContext("2d");
      if (!context) throw new Error("Could not convert the WebP texture for upload.");
      context.drawImage(image, 0, 0);
      const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/png"));
      if (!blob) throw new Error("Could not convert the WebP texture for upload.");
      if (blob.size > 16 * 1024 * 1024) {
        throw new Error("Converted Albedo texture is larger than 16 MB.");
      }
      return { blob, type: "image/png" };
    }
    if (!["image/png", "image/jpeg"].includes(type)) {
      throw new Error("Upload texture must be a PNG or JPEG image.");
    }
    if (selected.file.size > 16 * 1024 * 1024) {
      throw new Error("Upload texture must be 16 MB or smaller.");
    }
    return { blob: selected.file, type };
  }

  if (!state.loadedModel) return null;
  let image = null;
  state.loadedModel.traverse((node) => {
    if (image || !node.isMesh) return;
    const materials = Array.isArray(node.material) ? node.material : [node.material];
    for (const material of materials) {
      const texture = material.map;
      image = texture?.image || texture?.source?.data || null;
      if (image) break;
    }
  });
  if (!image) return null;

  const canvas = document.createElement("canvas");
  canvas.width = Math.max(1, image.naturalWidth || image.width || 1);
  canvas.height = Math.max(1, image.naturalHeight || image.height || 1);
  const context = canvas.getContext("2d");
  if (!context) throw new Error("Could not prepare the embedded Albedo texture.");
  context.drawImage(image, 0, 0, canvas.width, canvas.height);
  const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/png"));
  if (!blob) throw new Error("Could not export the embedded Albedo texture.");
  if (blob.size > 16 * 1024 * 1024) {
    throw new Error("Embedded Albedo texture is larger than 16 MB.");
  }
  return { blob, type: "image/png" };
}

async function startUploadJob(assetKey, texture) {
  if (!texture) {
    return requestJson("/api/jobs/upload", {
      method: "POST",
      body: JSON.stringify({ assetKey }),
    });
  }
  const response = await fetch(
    `/api/jobs/upload?assetKey=${encodeURIComponent(assetKey)}`,
    {
      method: "POST",
      headers: { "Content-Type": texture.type },
      body: texture.blob,
      cache: "no-store",
    },
  );
  let payload;
  try {
    payload = await response.json();
  } catch {
    throw new Error(`The local app returned an unreadable response (${response.status}).`);
  }
  if (!response.ok) {
    throw new Error(payload.error || `Upload request failed (${response.status}).`);
  }
  return payload;
}

function renderPatch(patch) {
  if (!patch) {
    state.patchToken = null;
    elements.patchPanel.hidden = true;
    return;
  }
  state.patchToken = patch.token;
  elements.patchPanel.hidden = false;
  const textureSummary = patch.textureAssetId
    ? ` Albedo decal: ${patch.textureAssetId}.`
    : "";
  elements.patchSummary.textContent = `${patch.assetKey} model asset: ${patch.assetId}.${textureSummary} Review the changes before applying.`;
  elements.patchNote.textContent = patch.note || "This patch updates the asset registry and production list.";
  elements.patchDiff.textContent = patch.diff || "No file changes were proposed.";
}

function wait(milliseconds) {
  return new Promise((resolve) => window.setTimeout(resolve, milliseconds));
}

async function monitorJob(jobId) {
  let latest;
  while (true) {
    latest = await requestJson(`/api/jobs/${encodeURIComponent(jobId)}`);
    displayLogs(latest.logs);
    setJobStatus(
      latest.status === "running" || latest.status === "queued"
        ? `${latest.kind === "export" ? "Export" : "Upload"} ${latest.status}`
        : latest.status === "completed"
          ? `${latest.kind === "export" ? "Export" : "Upload"} complete`
          : `${latest.kind === "export" ? "Export" : "Upload"} failed`,
      latest.status,
    );
    if (latest.status === "completed" || latest.status === "failed") break;
    await wait(800);
  }

  state.currentJob = null;
  updateActionButtons();
  if (latest.status === "failed") {
    showPageError(latest.error || "The process failed.");
    renderPatch(null);
    return latest;
  }

  clearPageError();
  if (latest.kind === "export") {
    await loadInventory();
    setJobStatus(`${latest.assetKey} GLB exported`, "completed");
  } else {
    state.lastUploadJob = jobId;
    renderPatch(latest.patch);
    setJobStatus(`${latest.assetKey} uploaded`, "completed");
  }
  return latest;
}

async function startJob(kind) {
  if (state.currentJob || state.startingJob) return;
  state.startingJob = true;
  clearPageError();
  renderPatch(null);
  displayLogs([]);
  updateActionButtons();
  const assetKey = state.selectedKey;
  if (!assetKey) {
    state.startingJob = false;
    updateActionButtons();
    return;
  }

  try {
    const payload =
      kind === "export"
        ? await requestJson("/api/jobs/export", {
            method: "POST",
            body: JSON.stringify({
              assetKey,
              script: elements.exportScript.value,
            }),
          })
        : await startUploadJob(assetKey, await selectedUploadTexture());
    state.currentJob = payload.jobId;
    state.startingJob = false;
    updateActionButtons();
    await monitorJob(payload.jobId);
  } catch (error) {
    state.currentJob = null;
    state.startingJob = false;
    updateActionButtons();
    showPageError(error.message);
    setJobStatus("Request failed", "failed");
  }
}

async function generateRequestSpecs() {
  elements.generateSpecsButton.disabled = true;
  elements.specStatus.textContent = "Generating missing request specs...";
  clearPageError();
  try {
    const result = await requestJson("/api/specs/generate", {
      method: "POST",
      body: JSON.stringify({}),
    });
    elements.specStatus.textContent =
      `${result.created.length} created, ${result.existing.length} existing, ` +
      `${result.total} model assets. Saved under ${result.directory}.`;
  } catch (error) {
    elements.specStatus.textContent = "Could not generate request specs.";
    showPageError(error.message);
  } finally {
    elements.generateSpecsButton.disabled = false;
  }
}

async function applyPatch() {
  const jobId = state.currentJobForPatch;
  if (!jobId || !state.patchToken) return;
  elements.confirmApplyButton.disabled = true;
  try {
    await requestJson(`/api/jobs/${encodeURIComponent(jobId)}/apply`, {
      method: "POST",
      body: JSON.stringify({ confirm: true, token: state.patchToken }),
    });
    elements.applyDialog.close();
    renderPatch(null);
    setJobStatus("Patch applied", "completed");
    await loadInventory();
  } catch (error) {
    elements.applyDialog.close();
    showPageError(error.message);
  } finally {
    elements.confirmApplyButton.disabled = false;
    updateActionButtons();
  }
}

function setFilter(filter) {
  state.activeFilter = filter;
  for (const button of elements.filterButtons) {
    const active = button.dataset.filter === filter;
    button.classList.toggle("is-active", active);
    button.setAttribute("aria-pressed", String(active));
  }
  renderInventory();
}

elements.generateSpecsButton.addEventListener("click", generateRequestSpecs);

function addTextureFiles(files) {
  for (const textureFile of state.externalTextures.values()) {
    URL.revokeObjectURL(textureFile.url);
  }
  state.externalTextures.clear();
  elements.textureFileSelect.replaceChildren();
  for (const [index, file] of [...files].entries()) {
    const id = `texture-${index}-${file.name}`;
    const url = URL.createObjectURL(file);
    state.externalTextures.set(id, { id, file, url });
    const option = document.createElement("option");
    option.value = id;
    option.textContent = file.name;
    elements.textureFileSelect.append(option);
  }
  elements.textureFileSelect.disabled = state.externalTextures.size === 0;
  if (state.externalTextures.size === 0) {
    const option = document.createElement("option");
    option.textContent = "No image selected";
    elements.textureFileSelect.append(option);
  }
  elements.textureHelp.textContent = state.externalTextures.size
    ? `${state.externalTextures.size} local image${state.externalTextures.size === 1 ? "" : "s"} ready for preview.`
    : "Embedded GLB maps appear below. Choose local images to preview or apply a map to the model.";
  renderTextureGallery(state.loadedModel);
}

function exporterFilename(value) {
  let name = value.trim();
  if (!name) throw new Error("Enter a name for the exporter.");
  if (!name.toLowerCase().endsWith(".py")) name += ".py";
  if (!name.startsWith("build_")) name = `build_${name}`;
  if (!/^build_[A-Za-z][A-Za-z0-9_]*\.py$/.test(name)) {
    throw new Error("Use a name like build_FrontierRifle.py.");
  }
  return name;
}

async function saveExporter() {
  clearPageError();
  elements.saveExporterButton.disabled = true;
  try {
    const name = exporterFilename(elements.newExporterName.value);
    const result = await requestJson("/api/exporters", {
      method: "POST",
      body: JSON.stringify({ name, source: elements.exporterSource.value }),
    });
    const payload = await requestJson("/api/assets");
    state.assets = payload.assets;
    updateSummary(payload.summary);
    renderScripts(payload.scripts);
    renderInventory();
    elements.exportScript.value = result.name;
    elements.exporterFileName.textContent = `${result.name} saved in assets/blender/Firearms.`;
    elements.exporterSource.value = "";
    elements.newExporterName.value = "";
    state.scriptNameTouched = false;
    updateActionButtons();
  } catch (error) {
    showPageError(error.message);
  } finally {
    elements.saveExporterButton.disabled = false;
  }
}

async function importSelectedGlb() {
  const asset = state.assets.find((item) => item.key === state.selectedKey);
  const file = state.previewFile;
  if (!asset || !file || !state.previewReady || state.importing) return;
  state.importing = true;
  elements.confirmImportButton.disabled = true;
  updateActionButtons();
  clearPageError();
  try {
    const response = await fetch(
      `/api/models/import?assetKey=${encodeURIComponent(asset.key)}&overwrite=true`,
      {
        method: "POST",
        headers: { "Content-Type": "model/gltf-binary" },
        body: file,
        cache: "no-store",
      },
    );
    const payload = await response.json();
    if (!response.ok) throw new Error(payload.error || `Import failed (${response.status}).`);
    elements.importDialog.close();
    elements.localGlbFile.value = "";
    await loadInventory();
    setJobStatus(`${payload.filename} imported`, "completed");
  } catch (error) {
    elements.importDialog.close();
    showPageError(error.message);
  } finally {
    state.importing = false;
    elements.confirmImportButton.disabled = false;
    updateActionButtons();
  }
}

elements.chooseGlbButton.addEventListener("click", () => elements.localGlbFile.click());
elements.localGlbFile.addEventListener("change", () => {
  loadLocalGlbFile(elements.localGlbFile.files?.[0]);
});
elements.importGlbButton.addEventListener("click", () => {
  const asset = state.assets.find((item) => item.key === state.selectedKey);
  if (!asset || !state.previewFile || !state.previewReady) return;
  elements.importConfirmCopy.textContent =
    `This file will be copied to ${asset.targetPath}. ` +
    "If that file exists, it will be replaced.";
  elements.importDialog.showModal();
});
elements.confirmImportButton.addEventListener("click", (event) => {
  event.preventDefault();
  importSelectedGlb();
});
elements.importDialog.addEventListener("click", (event) => {
  if (event.target === elements.importDialog) elements.importDialog.close();
});

elements.chooseExporterButton.addEventListener("click", () => elements.exporterFile.click());
elements.exporterFile.addEventListener("change", async () => {
  const file = elements.exporterFile.files?.[0];
  if (!file) return;
  try {
    elements.exporterSource.value = await file.text();
    elements.exporterFileName.textContent = `Loaded ${file.name}. Review the code before saving.`;
    if (!state.scriptNameTouched) {
      const base = file.name
        .replace(/\.py$/i, "")
        .replace(/[^A-Za-z0-9_]/g, "_")
        .replace(/^[^A-Za-z]+/, "");
      elements.newExporterName.value = base.startsWith("build_")
        ? base
        : `build_${base || "Exporter"}`;
    }
    clearPageError();
  } catch (error) {
    showPageError(`Could not read the selected Python file: ${error.message}`);
  } finally {
    elements.exporterFile.value = "";
  }
});
elements.newExporterName.addEventListener("input", () => {
  state.scriptNameTouched = true;
});
elements.saveExporterButton.addEventListener("click", saveExporter);

elements.chooseTexturesButton.addEventListener("click", () => elements.textureFiles.click());
elements.textureFiles.addEventListener("change", () => {
  addTextureFiles(elements.textureFiles.files || []);
  elements.textureFiles.value = "";
  updateActionButtons();
});
elements.textureFileSelect.addEventListener("change", updateActionButtons);
elements.applyTextureButton.addEventListener("click", applyLocalTexture);

elements.inventoryList.addEventListener("click", (event) => {
  const button = event.target.closest("button[data-key]");
  if (!button) return;
  state.selectedKey = button.dataset.key;
  const asset = state.assets.find((item) => item.key === state.selectedKey);
  if (asset) loadModel(asset);
});

elements.modelSearch.addEventListener("input", renderInventory);
for (const button of elements.filterButtons) {
  button.addEventListener("click", () => setFilter(button.dataset.filter));
}
elements.refreshButton.addEventListener("click", loadInventory);
elements.exportButton.addEventListener("click", () => startJob("export"));
elements.uploadButton.addEventListener("click", () => startJob("upload"));
elements.applyButton.addEventListener("click", () => {
  const job = state.lastUploadJob;
  if (!job || !state.patchToken) return;
  state.currentJobForPatch = job;
  elements.applyDialog.showModal();
});
elements.confirmApplyButton.addEventListener("click", (event) => {
  event.preventDefault();
  applyPatch();
});
elements.applyDialog.addEventListener("click", (event) => {
  if (event.target === elements.applyDialog) elements.applyDialog.close();
});

initializeViewer();
loadInventory();
