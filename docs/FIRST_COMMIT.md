# First commit checklist

This checklist is for publishing the repository as `koi-jump` for the first
time.

## 1. Before the first commit

- [ ] Godot 4.7 or newer is installed.
- [ ] The project opens and runs with **F5** (main menu → Play → game over → Try Again).
- [ ] The project has been opened once in the editor, so Godot generated the
      `.import` files next to the images in `assets/art/` and the `.wav` files.
      Commit those `.import` files.
- [ ] `.godot/` is **not** staged (check with `git status`).
- [ ] No keystores or credentials are staged (`*.keystore`, `*.jks`,
      `export_credentials.cfg`).
- [ ] `LICENSE` (GPL 3) and `assets/LICENSE` (CC BY-SA 4.0) are present.
- [ ] `ASSETS.md` lists every asset with its licence.
- [ ] `README.md` renders correctly on GitHub.
- [ ] `export_presets.cfg` is present (CI needs it).
- [ ] `.gitignore` and `.gitattributes` are present.
- [ ] The headless smoke test passes:

  ```bash
  godot --headless --path . --import
  godot --headless --fixed-fps 60 --path . res://tests/smoke_test.tscn
  ```

## 2. Exact git commands

Run these from the directory that contains the project folder. Replace
`<your-username>` with your GitHub username.

```bash
cd koi-jump
git init
git add .
git status                 # review: no .godot/, no build/, no secrets
git commit -m "Initial commit: Koi Jump, an endless vertical jumper in Godot 4"
git branch -M main
git remote add origin https://github.com/<your-username>/koi-jump.git
git push -u origin main
```

If you connect with SSH instead of HTTPS, use this remote line instead:

```bash
git remote add origin git@github.com:<your-username>/koi-jump.git
```

Before you push, create the **empty** `koi-jump` repository on GitHub. Do **not**
add a README, licence or `.gitignore` there, otherwise the first push will be
rejected because the histories differ.

Alternatively, with the GitHub CLI, you can create the repository and push in one
step:

```bash
gh repo create koi-jump --public --source=. --remote=origin --push
```

## 3. After the first push

- [ ] Open the **Actions** tab. The **CI** workflow should go green.
- [ ] Add a repository description and the suggested topics: `godot`, `godot4`,
      `gdscript`, `endless-jumper`, `mobile-game`, `open-source`, `koi`. Use the
      cog icon next to **About** on the repository page, or run:

      ```bash
      gh repo edit --add-topic godot --add-topic godot4 --add-topic gdscript --add-topic endless-jumper --add-topic mobile-game --add-topic open-source --add-topic koi
      ```

- [ ] Enable **Issues** and **Discussions** in the repository settings.
- [ ] Protect the `main` branch and require the **CI** status check to pass
      before merging.

## 4. Cutting the first release

```bash
git tag v0.1.0
git push origin v0.1.0
```

Pushing the tag starts the **Release builds** workflow. It exports Linux,
Windows, Web and the Android test APK, and attaches them with the screenshots
to a GitHub Release.

For Android, iOS and macOS builds, see [EXPORTING.md](EXPORTING.md).
