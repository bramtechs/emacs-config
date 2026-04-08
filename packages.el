(defvar my/package-list
  '(aggressive-indent
    auto-complete
    autothemer
    clang-format
    cmake-mode
    csv-mode
    d-mode
    docker-compose-mode
    dockerfile-mode
    editorconfig
    exec-path-from-shell
    fsharp-mode
    git
    github-dark-vscode-theme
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
    oblivion-theme
    obsidian-theme
    pdf-tools
    php-mode
    quelpa
    rainbow-mode
    shader-mode
    typescript-mode
    use-package
    yaml-mode
    rg)
  "Packages that should always be installed for this config.")

(require 'seq)

(setq package-user-dir
      (expand-file-name (locate-user-emacs-file "packages/")))
(setq package-gnupghome-dir
      (expand-file-name (locate-user-emacs-file "elpa/gnupg/")))
(make-directory package-user-dir t)
(make-directory package-gnupghome-dir t)

(require 'package)

(defun my/find-first-existing-file (paths)
  "Return the first existing file from PATHS."
  (seq-find #'file-exists-p paths))

(defun my/preferred-gpg-program ()
  "Return the preferred GPG executable for this system.

On Windows, prefer a native Gpg4win/GnuPG install over MSYS/Cygwin/Git
variants, since the latter can mis-handle the `--homedir' path that Emacs
passes for package signature verification."
  (cond
   ((eq system-type 'windows-nt)
    (or (my/find-first-existing-file
         '("C:/Program Files (x86)/GnuPG/bin/gpg.exe"
           "C:/Program Files/GnuPG/bin/gpg.exe"
           "C:/Program Files (x86)/Gpg4win/bin/gpg.exe"
           "C:/Program Files/Gpg4win/bin/gpg.exe"))
        (let ((gpg (or (executable-find "gpg.exe")
                       (executable-find "gpg2.exe")
                       (executable-find "gpg"))))
          (unless (and gpg
                       (string-match-p
                        (regexp-opt '("/Git/" "\\Git\\" "/msys64/" "\\msys64\\"
                                      "/cygwin" "\\cygwin"))
                        gpg))
            gpg))))
   (t
    (or (executable-find "gpg2")
        (executable-find "gpg")))))

(let ((gpg-program (my/preferred-gpg-program)))
  (cond
   (gpg-program
    (setq epg-gpg-program gpg-program))
   ((eq system-type 'windows-nt)
    (setq package-check-signature nil)
    (message "No suitable native GPG found; package signature verification is disabled. Install Gpg4win to re-enable it.")))))

(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)

(unless package--initialized
  (package-initialize))

(defun my/package-installed-or-available-p (package)
  "Return non-nil when PACKAGE is installed or present in archive contents."
  (or (package-installed-p package)
      (assoc package package-archive-contents)))

(defun my/bootstrap-gnu-elpa-keyring ()
  "Install or update `gnu-elpa-keyring-update' if needed.

GNU ELPA signing keys expire periodically, so a fresh Emacs install can hit
signature verification failures until this package is present.  We temporarily
relax signature checks only for this package bootstrap, then restore them."
  (let ((package-check-signature-original package-check-signature))
    (unwind-protect
        (let ((package-check-signature nil))
          (package-refresh-contents)
          (cond
           ((not (package-installed-p 'gnu-elpa-keyring-update))
            (package-install 'gnu-elpa-keyring-update))
           ((fboundp 'package-upgrade)
            (ignore-errors
              (package-upgrade 'gnu-elpa-keyring-update))))
      (setq package-check-signature package-check-signature-original))))

(defun my/refresh-package-contents-if-needed (packages)
  "Refresh archive contents when PACKAGES are missing from local metadata."
  (when (or (null package-archive-contents)
            (seq-some (lambda (package)
                        (not (my/package-installed-or-available-p package)))
                      packages))
    (package-refresh-contents)))

(defun my/ensure-packages-installed ()
  "Install every package listed in `my/package-list'."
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
