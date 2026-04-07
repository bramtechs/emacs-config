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

(setq package-user-dir "~/.emacs.d/packages")

(require 'package)
(require 'seq)

(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)

(unless package--initialized
  (package-initialize))

(defun my/package-installed-or-available-p (package)
  "Return non-nil when PACKAGE is installed or present in archive contents."
  (or (package-installed-p package)
      (assoc package package-archive-contents)))

(defun my/ensure-packages-installed ()
  "Install every package listed in `my/package-list'."
  (let ((missing-packages
         (seq-remove #'package-installed-p my/package-list)))
    (when missing-packages
      (when (or (null package-archive-contents)
                (seq-some (lambda (package)
                            (not (my/package-installed-or-available-p package)))
                          missing-packages))
        (package-refresh-contents))

      (dolist (package missing-packages)
        (unless (package-installed-p package)
          (package-install package))))))

(my/ensure-packages-installed)

;; ensure shell path is used on macOS and other GUI sessions
(when (and (memq window-system '(mac ns x))
           (require 'exec-path-from-shell nil t))
  (exec-path-from-shell-initialize))
