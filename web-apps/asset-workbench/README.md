# Beyond the Wall Asset Workbench

A local-only browser app for browsing all weapon and prop model rows in the production list, previewing local GLB files, generating model request specs, running approved Blender exporters, uploading models with Albedo textures, and reviewing the proposed project patch.

## Run on Windows

1. Install Node.js and Python 3.10 or newer. Blender 5.2 should be installed for exports.
2. From the repository root, install the local viewer dependency:

   ```powershell
   Set-Location "web-apps\asset-workbench"
   npm.cmd install
   ```

3. If `blender.exe` is not on `PATH`, set `BLENDER_EXE` in the same PowerShell window:

   ```powershell
   $env:BLENDER_EXE = "C:\path\to\Blender\blender.exe"
   ```

4. Start the app:

   ```powershell
   python app.py
   ```

5. Open `http://127.0.0.1:8765` in a browser. Stop the server with `Ctrl+C`.

The inventory reads the 3D model section of `ASSET_PRODUCTION_LIST.md`, excludes monster entries and character outfits/NPCs, and separates weapons from props. Existing GLBs are found throughout `assets/blender`. New imported weapons go to `assets/blender/Firearms`; new props go to `assets/blender/PropsAndWorld`. Existing model files keep their current folder.

Select **Generate missing specs** to create one request brief per indexed model in `assets/model-requests/<AssetKey>.md`. Existing briefs are never overwritten. Specs include source-specific design boundaries, known Blender metrics when available, material and Roblox integration notes, plus export and QA requirements. Unknown dimensions and mesh budgets stay marked for measurement or approval instead of being guessed. Weapon specs include a `Handle` point; only two-handed weapons include `SecondHandle`. Prop specs have no grip-point fields.

Exporter scripts are discovered and saved under `assets/blender/Firearms`. Scripts receive `ASSET_KEY`, `ASSET_OUTPUT_PATH`, and `ASSET_OUTPUT_DIR` in their process environment. For new generic exporters, write the selected model to `ASSET_OUTPUT_PATH`; saving a script checks syntax but does not execute it.

## Import and preview local files

Select a model, then choose **Choose GLB file** to preview a `.glb` directly from your computer. The preview lists embedded material maps and can apply local PNG, JPEG, or WebP images without modifying the GLB. Choose **Use for selected asset** and confirm to copy the file to that model's target path. Existing files are replaced only after confirmation. GLBs are limited to 100 MB.

To add an exporter from the page, choose a `.py` file or paste Python into the editor, give it a name such as `build_FrontierRifle.py`, then validate and save it. Saving checks Python syntax and does not overwrite existing scripts. Review scripts before running them: a saved script executes in Blender with the same local project permissions as the app.

## Upload and patch flow

Export does not upload automatically. Select a model, run an exporter, inspect the GLB and texture, then choose **Upload GLB + Albedo texture** when ready. The workbench uploads the selected local image as an Albedo decal, or extracts the embedded base-color map when no local image is selected, then uploads the GLB in the same job. WebP is converted to PNG for upload. Texture files are limited to 16 MB. If the GLB has no embedded base-color map and no local image is selected, only the model is uploaded.

The existing uploader creates new Roblox assets; it does not overwrite cloud assets. After both uploads succeed, the app previews a patch for the model ID, Albedo decal ID, and matching production-list row. Choose **Review and apply patch**, inspect the diff, then confirm. The app rejects stale previews if either project file changed after the diff was generated. If one cloud upload succeeds and the next fails, its asset ID remains in process output, but the incomplete upload is not patched automatically.

## Safety and scope

- The server binds to `127.0.0.1`; there is no remote hosting or cross-origin API.
- The browser receives no API key. Upload and export are server-side subprocesses launched without a shell.
- Only exporter scripts in the approved Firearms folder can run.
- Roblox uploads are real external actions and happen only after the upload button is selected.
- The app indexes weapons and props, not monsters or the animation backlog.
- No Roblox upload or Blender export is started when the app launches.
