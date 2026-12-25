(defvar my/package-list
  '(aggressive-indent
    auto-complete
    autothemer
    clang-format
    cmake-mode
    csv-mode
    csharp-mode
    d-mode
    docker-compose-mode
    dockerfile-mode
    editorconfig
    exec-path-from-shell
    fsharp-mode
    git
    github-dark-vscode-theme
    gnu-elpa-keyring-update
    gruvbox-theme
    groovy-mode
    hl-todo
    jetbrains-darcula-theme
    jsonrpc
    koopa-mode
    kotlin-mode
    lsp-mode
    lua-mode
    magit
    make-color
    multiple-cursors
    nix-mode
    prettier
    oblivion-theme
    obsidian-theme
    pdf-tools
    php-mode
    quelpa
    rainbow-mode
    rust-mode
    shader-mode
    typescript-mode
    tree-sitter
    tree-sitter-langs
    use-package
    yaml-mode
    rg)
  "Packages that should always be installed for this config.")

(require 'seq)

(setq package-user-dir
      (convert-standard-filename
       (expand-file-name "packages/" user-emacs-directory)))
(setq package-gnupghome-dir
      (convert-standard-filename
       (expand-file-name "elpa/gnupg/" user-emacs-directory)))

(make-directory package-user-dir t)
(make-directory package-gnupghome-dir t)

(require 'package)

(defun my/find-first-existing-file (paths)
  "Return the first existing file from PATHS."
  (seq-find #'file-exists-p paths))

(defun my/preferred-gpg-program ()
  "Return the preferred GPG executable for this system.

On Windows, prefer a native Gpg4win/GnuPG install over MSYS/Cygwin/Git
`usr/bin` variants, since the latter can mis-handle the `--homedir` path that
Emacs passes for package signature verification."
  (cond
   ((eq system-type 'windows-nt)
    (or (my/find-first-existing-file
         '("C:/Program Files/Gpg4win/bin/gpg.exe"
           "C:/Program Files (x86)/Gpg4win/bin/gpg.exe"
           "C:/Program Files/GnuPG/bin/gpg.exe"
           "C:/Program Files (x86)/GnuPG/bin/gpg.exe"
           "C:/Program Files/Git/mingw64/bin/gpg.exe"))
        (let ((gpg (or (executable-find "gpg.exe")
                       (executable-find "gpg2.exe")
                       (executable-find "gpg"))))
          (unless (and gpg
                       (string-match-p
                        (regexp-opt '("/Git/usr/bin/" "\\Git\\usr\\bin\\"
                                      "/msys64/" "\\msys64\\"
                                      "/cygwin/" "\\cygwin\\"))
                        gpg))
            gpg))))
   (t
    (or (executable-find "gpg2")
        (executable-find "gpg")))))

(let ((gpg-program (my/preferred-gpg-program)))
  (cond
   (gpg-program
    (setq epg-gpg-program (convert-standard-filename gpg-program)))
   ((eq system-type 'windows-nt)
    (setq package-check-signature nil)
    (message "No suitable native GPG found; package signature verification is disabled. Install Gpg4win to re-enable it."))))

(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)

(unless package--initialized
  (package-initialize))

(defun my/package-installed-or-available-p (package)
  "Return non-nil when PACKAGE is installed or present in archive contents."
  (or (package-installed-p package)
      (assoc package package-archive-contents)))

(defun my/bootstrap-gnu-elpa-keyring ()
  "Install `gnu-elpa-keyring-update` with temporary relaxed checks if needed.

GNU ELPA signing keys expire periodically.  A fresh Emacs install can therefore
fail to verify GNU ELPA metadata before it has the updated keyring package.
This bootstrap is only used when that package is not installed yet."
  (unless (package-installed-p 'gnu-elpa-keyring-update)
    (let ((package-check-signature-original package-check-signature))
      (unwind-protect
          (let ((package-check-signature nil))
            (package-refresh-contents)
            (package-install 'gnu-elpa-keyring-update))
        (setq package-check-signature package-check-signature-original)))))

(defun my/refresh-package-contents-if-needed (packages)
  "Refresh archive contents when PACKAGES are missing from local metadata."
  (when (or (null package-archive-contents)
            (seq-some (lambda (package)
                        (not (my/package-installed-or-available-p package)))
                      packages))
    (package-refresh-contents)))

(defun my/ensure-packages-installed ()
  "Install every package listed in `my/package-list`."
  (let ((missing-packages (seq-remove #'package-installed-p my/package-list)))
    (when missing-packages
      (my/bootstrap-gnu-elpa-keyring)
      (my/refresh-package-contents-if-needed missing-packages)
      (dolist (package missing-packages)
        (unless (package-installed-p package)
          (package-install package))))))

(my/ensure-packages-installed)

;; ensure shell path is used on macOS and other GUI sessions
(when (and (memq window-system '(mac ns x))
           (require 'exec-path-from-shell nil t))
  (exec-path-from-shell-initialize))
