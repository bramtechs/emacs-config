;; -*- lexical-binding: t; -*-
(let ((config-dir (file-name-directory (or load-file-name buffer-file-name default-directory))))
  (load-file (expand-file-name "packages.el" config-dir)))

(custom-set-variables
 '(inhibit-startup-message t)
 '(inhibit-splash-screen t)
 '(initial-scratch-message nil))

(require 'color)

(cua-mode 1)
(menu-bar-mode -1)
(tool-bar-mode -1)
(scroll-bar-mode -1)

(defun system-dark-mode-p ()
  (cond
   ((eq system-type 'darwin)
    (string-match-p
     "Dark"
     (shell-command-to-string
      "defaults read -g AppleInterfaceStyle 2>/dev/null")))

   ((eq system-type 'windows-nt)
    (let* ((registry-value
            (when (fboundp 'w32-read-registry)
              (w32-read-registry
               'HKCU
               "Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize"
               "AppsUseLightTheme")))
           (light-theme-enabled
            (cond
             ((integerp registry-value) (> registry-value 0))
             ((stringp registry-value)
              (not (string= "0"
                            (replace-regexp-in-string
                             "^0x" ""
                             (downcase (string-trim registry-value))))))
             (t
              (let ((output (shell-command-to-string
                             "reg query HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize /v AppsUseLightTheme 2>nul")))
                (if (string-match "REG_DWORD[[:space:]]+0x\\([0-9a-fA-F]+\\)" output)
                    (> (string-to-number (match-string 1 output) 16) 0)
                  t))))))
      (not light-theme-enabled)))

   ((eq system-type 'gnu/linux)
    (if (executable-find "gsettings")
        (string-match-p
         "dark"
         (downcase
          (shell-command-to-string
           "gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null")))
      t))

   (t nil)))

(defun my/theme-background-mode ()
  "Return the appropriate `frame-background-mode' for the active theme."
  (let* ((background (face-background 'default nil t))
         (background-rgb (and background
                              (stringp background)
                              (color-name-to-rgb background))))
    (if (and background-rgb
             (color-dark-p background-rgb))
        'dark
      'light)))

(defun my/refresh-theme-ui (&optional frame)
  "Refresh GUI frame state after a theme change.

When FRAME is non-nil, only refresh that frame."
  (setq frame-background-mode (my/theme-background-mode))
  (dolist (current-frame (if frame (list frame) (frame-list)))
    (when (display-graphic-p current-frame)
      (with-selected-frame current-frame
        (frame-set-background-mode current-frame)
        (force-mode-line-update t)
        (redraw-frame current-frame)))))

(defun my/load-theme-as-switch (original theme &optional no-confirm no-enable)
  "Treat `load-theme' as a theme switch instead of stacking themes."
  (unless no-enable
    (mapc #'disable-theme custom-enabled-themes))
  (prog1
      (funcall original theme no-confirm no-enable)
    (unless no-enable
      (my/refresh-theme-ui))))

(defun my/after-enable-theme (&rest _)
  "Refresh GUI state after enabling a theme."
  (my/refresh-theme-ui))

(advice-add 'load-theme :around #'my/load-theme-as-switch)
(advice-add 'enable-theme :after #'my/after-enable-theme)
(add-hook 'after-make-frame-functions #'my/refresh-theme-ui)

(if (system-dark-mode-p)
    (load-theme 'gruvbox t)
  (load-theme 'leuven t))

(setq ring-bell-function 'ignore)
(setq set-message-beep 'silent)

;; no wrap
(set-default 'truncate-lines t)

(setq use-short-answers t)

;; Reload CRLF files with DOS EOL conversion if carriage returns are visible.
(defun my/fix-visible-crlf ()
  "Reopen the current file when CRLF line endings show up as literal `^M'."
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (save-excursion
               (goto-char (point-min))
               (re-search-forward "\r$" nil t)))
    (let ((coding-system-for-read
           (coding-system-change-eol-conversion
            (or buffer-file-coding-system 'undecided)
            'dos)))
      (revert-buffer t t t))))

(add-hook 'find-file-hook #'my/fix-visible-crlf)

;; vscode-like file opening
(global-set-key (kbd "C-x p") 'project-find-file)

;; set font
(let ((text-height (if (or (eq system-type 'darwin) (eq system-type 'gnu/linux)) 120 111)))
  (set-face-attribute 'default nil
                      :family "Fira Mono"
                      :height text-height))

(setq cua-auto-tabify-rectangles nil) ;; Don't tabify after rectangle commands
(transient-mark-mode 1)               ;; No region when it is not highlighted
(setq cua-keep-region-after-copy t)

;; switch to header
(global-set-key (kbd "C-x <return>") 'ff-find-other-file)

;; autocomplete word
(global-set-key (kbd "C-<tab>") 'dabbrev-expand)

;; compile key
(global-set-key (kbd "<f7>") 'compile)

;; Disable the default quit chord to avoid accidental Emacs exits.
(global-unset-key (kbd "C-x C-c"))

;; Fix MacOS' weird Home and End keys
(when (eq system-type 'darwin)
  (use-package emacs
    :config
    (global-set-key (kbd "<home>") 'move-beginning-of-line)
    (global-set-key (kbd "<end>") 'move-end-of-line)
    (global-set-key (kbd "S-<home>") (lambda () (interactive)
                                       (push-mark)
                                       (move-beginning-of-line)))
    (global-set-key (kbd "S-<end>") (lambda () (interactive)
                                      (push-mark)
                                      (move-end-of-line)))))

;; auto kill process when recompiling
(setq compilation-always-kill t)
(setq compilation-scroll-output t)

;; save all modified buffers without asking before compilation
(setq compilation-ask-about-save nil)
(setq grep-save-buffers t)

(with-eval-after-load 'compile
  ;; `clang-cl` uses MSVC-style locations but without the `C1234` diagnostic
  ;; codes Emacs' built-in `msft` matcher expects.
  (add-to-list 'compilation-error-regexp-alist-alist
               '(clang-cl
                 "^\\(.*\\)(\\([0-9]+\\)\\(?:,\\([0-9]+\\)\\)?): \\(?:\\(warning\\)\\|\\(note\\)\\|fatal error\\|error\\):"
                 1 2 3 (4 . 5)))
  (add-to-list 'compilation-error-regexp-alist 'clang-cl))

(defun edit-config ()
  (interactive)
  (find-file
   (cond
    ((eq system-type 'windows-nt) "C:/dev/emacs-config/emacs.el")
    ((file-exists-p "~/dev/emacs-config/emacs.el") "~/dev/emacs-config/emacs.el")
    (t "/mnt/c/dev/emacs-config/emacs.el"))))

;; shorthands
(defun mwb ()
  (interactive)
  (mark-whole-buffer))
(defun mhb ()
  (interactive)
  (mark-whole-buffer))

;; Copyright snippets
(defun mit-license ()
  (interactive)
  (goto-char (point-min))
  (insert "MIT License\n\n")
  (insert "Copyright (c) " (format-time-string "%Y") ". Doomhowl Interactive - bramtechs/brambasiel\n\n")
  (insert "Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the \"Software\"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE."))

(defun add-copyright ()
  (interactive)
  (goto-char (point-min))
  (insert "/*\n")
  (insert " * Copyright (c) " (format-time-string "%Y") ". Doomhowl Interactive - All Rights Reserved\n")
  (insert " * Redistribution and use in source and binary forms, with or without modification are not permitted\n")
  (insert " * without the prior written permission of Doomhowl Interactive.\n")
  (insert " *\n")
  (insert " * File created on: " (format-time-string "%d-%m-%Y") "\n")
  (insert " */\n\n"))

(defun add-copyright-mit ()
  (interactive)
  (goto-char (point-min))
  (insert "/*\n")
  (insert " * Copyright (c) " (format-time-string "%Y") ". Doomhowl Interactive - bramtechs/brambasiel\n")
  (insert " * MIT License. Absolutely no warranty.\n")
  (insert " * \n")
  (insert " * File created on: " (format-time-string "%d-%m-%Y") "\n")
  (insert " */\n\n"))

;; map zoom to sane bindings
(global-set-key (kbd "C-+") 'text-scale-increase)
(global-set-key (kbd "C--") 'text-scale-decrease)

(defun my-cc-mode-setup ()
  "Custom setup for C/C++ files and headers."

  (c-set-style "stroustrup")
  (setq c-doc-comment-style '((c-mode . gtkdoc)
                              (c++-mode . doxygen)))

  (c-set-offset 'innamespace 0)

  (when (and (buffer-file-name)
             (not (file-exists-p (buffer-file-name)))
             (or (string-match "\\.\\(c\\|cpp\\|cppm\\|h\\|hpp\\|cc\\|hh\\|java\\)\\'" (buffer-file-name))))
    ;; Insert a header if the file is new
    (add-copyright)

    ;; check if header add pragma once
    (if (string-match "\\.\\(h\\|hpp\\|hh\\)\\'" (buffer-file-name))
		(insert "#pragma once\n\n")
      (insert "#include \""))

    ;; Move the cursor to the end of the header
    (goto-char (point-max))
    (message "Added license text for this file"))

  (setq tab-width 4)
  (setq standard-indent 4)
  (setq c-basic-offset 4))

(defvar my/clangd-executable
  (or (executable-find "clangd")
      (and (eq system-type 'windows-nt)
           (seq-find #'file-exists-p
                     '("C:/Program Files/LLVM/bin/clangd.exe"
                       "C:/msys64/mingw64/bin/clangd.exe"
                       "C:/tools/llvm/bin/clangd.exe"))))
  "Path to the clangd executable, if available.")

(when my/clangd-executable
  (setq lsp-clients-clangd-executable my/clangd-executable))

(defvar my/rust-analyzer-executable
  (or (executable-find "rust-analyzer")
      (seq-find #'file-exists-p
                (delq nil
                      (list
                       (expand-file-name
                        (if (eq system-type 'windows-nt)
                            "~/.cargo/bin/rust-analyzer.exe"
                          "~/.cargo/bin/rust-analyzer"))
                       (and (eq system-type 'windows-nt)
                            "C:/msys64/mingw64/bin/rust-analyzer.exe")
                       "/usr/local/bin/rust-analyzer"
                       "/opt/homebrew/bin/rust-analyzer"))))
  "Path to the rust-analyzer executable, if available.")

(when my/rust-analyzer-executable
  (setq lsp-rust-analyzer-server-command (list my/rust-analyzer-executable)))

(defvar my/typescript-language-server-executable
  (or (executable-find "typescript-language-server")
      (and (eq system-type 'windows-nt)
           (seq-find #'file-exists-p
                     (delq nil
                           (list
                            (executable-find "typescript-language-server.cmd")
                            (expand-file-name
                             "~/AppData/Roaming/npm/typescript-language-server.cmd")
                            (expand-file-name
                             "~/scoop/shims/typescript-language-server.cmd")
                            "C:/Program Files/nodejs/typescript-language-server.cmd")))))
  "Path to the typescript-language-server executable, if available.")

(when my/typescript-language-server-executable
  (setq lsp-clients-typescript-tls-path my/typescript-language-server-executable))

(defvar my/omnisharp-executable
  (or (executable-find "OmniSharp")
      (executable-find "omnisharp")
      (seq-find #'file-exists-p
                (delq nil
                      (list
                       (expand-file-name
                        (if (eq system-type 'windows-nt)
                            "~/.omnisharp/omnisharp-roslyn/OmniSharp.exe"
                          "~/.omnisharp/omnisharp-roslyn/OmniSharp"))
                       (and (eq system-type 'windows-nt)
                            "C:/msys64/mingw64/bin/OmniSharp.exe")
                       "/usr/local/bin/OmniSharp"
                       "/opt/homebrew/bin/OmniSharp"))))
  "Path to the OmniSharp executable, if available.")

(when my/omnisharp-executable
  (setq lsp-csharp-server-path my/omnisharp-executable))

(defun my/global-lsp-stop-active-sessions ()
  "Disconnect active LSP sessions in all buffers."
  (when (fboundp 'lsp-disconnect)
    (dolist (buffer (buffer-list))
      (with-current-buffer buffer
        (when (bound-and-true-p lsp-mode)
          (ignore-errors
            (lsp-disconnect)))))))

(defun my/lsp-autostart-enabled-p ()
  "Return non-nil when automatic LSP startup is enabled."
  global-lsp-mode)

(define-minor-mode global-lsp-mode
  "Toggle automatic LSP startup from this config's language hooks."
  :global t
  :init-value nil
  (unless global-lsp-mode
    (my/global-lsp-stop-active-sessions)))

(defun my-c-family-lsp-setup ()
  "Enable clangd-backed LSP for C-family buffers when available."
  (when (my/lsp-autostart-enabled-p)
    (if (not my/clangd-executable)
      (message "clangd not found; install clangd to enable C/C++ LSP")
      (when (require 'lsp-mode nil t)
        (setq-local lsp-disabled-clients '(ccls))
        (lsp-deferred)))))

(defun my-rust-lsp-setup ()
  "Enable rust-analyzer-backed LSP for Rust buffers when available."
  (when (my/lsp-autostart-enabled-p)
    (if (not my/rust-analyzer-executable)
      (message "rust-analyzer not found; install rust-analyzer to enable Rust LSP")
      (when (require 'lsp-mode nil t)
        (lsp-deferred)))))

(defun my-typescript-lsp-setup ()
  "Enable TypeScript/JavaScript LSP when available."
  (when (my/lsp-autostart-enabled-p)
    (if (not my/typescript-language-server-executable)
      (message
       (concat
        "typescript-language-server not found; install it with "
        "`npm install -g typescript typescript-language-server` "
        "to enable TypeScript LSP"))
      (when (require 'lsp-mode nil t)
        (require 'lsp-javascript nil t)
        (lsp-deferred)))))

(defun my-csharp-lsp-setup ()
  "Enable OmniSharp-backed LSP for C# buffers when available."
  (when (my/lsp-autostart-enabled-p)
    (if (not my/omnisharp-executable)
      (message
       (concat
        "OmniSharp not found; install it with "
        "`M-x lsp-install-server` and select `omnisharp`, "
        "or download it from https://github.com/OmniSharp/omnisharp-roslyn "
        "to enable C# LSP"))
      (when (require 'lsp-mode nil t)
        (lsp-deferred)))))

(defun my/csharp-lsp-format-buffer ()
  "Format the current C# buffer via LSP when a server is attached.
No-ops when LSP is inactive, so saves work normally without a server.
Formatting errors are reported but never abort the save."
  (when (and (bound-and-true-p lsp-mode)
             (fboundp 'lsp-workspaces)
             (lsp-workspaces))
    (condition-case err
        (lsp-format-buffer)
      (error (message "C# format-on-save failed: %s" (error-message-string err))))))

(defun my-csharp-format-on-save-setup ()
  "Enable LSP format-on-save for the current C# buffer."
  (add-hook 'before-save-hook #'my/csharp-lsp-format-buffer nil t))

(defun my-enable-clang-format-on-save ()
  "Enable clang-format on save for C and C++ buffers."
  (when (require 'clang-format nil t)
    (clang-format-on-save-mode 1)))

;; Tree-sitter for C# via tree-sitter-langs (precompiled grammars, no compiler needed)
(defun my-csharp-tree-sitter-setup ()
  "Enable tree-sitter highlighting for C# buffers via tree-sitter-langs."
  (when (require 'tree-sitter-langs nil t)
    (tree-sitter-mode 1)
    (tree-sitter-hl-mode 1)))

(add-hook 'csharp-mode-hook #'my-csharp-tree-sitter-setup)
(add-hook 'csharp-mode-hook #'my-csharp-format-on-save-setup)

(add-to-list 'auto-mode-alist '("\\.cppm\\'" . c++-mode))

;; Add the function to C and C++ mode hooks
(add-hook 'c-mode-hook #'my-cc-mode-setup)
(add-hook 'c++-mode-hook #'my-cc-mode-setup)
(add-hook 'objc-mode-hook #'my-cc-mode-setup)
(add-hook 'c-mode-hook #'my-c-family-lsp-setup)
(add-hook 'c++-mode-hook #'my-c-family-lsp-setup)
(add-hook 'objc-mode-hook #'my-c-family-lsp-setup)
(add-hook 'c-mode-hook #'my-enable-clang-format-on-save)
(add-hook 'c++-mode-hook #'my-enable-clang-format-on-save)
(add-hook 'c-ts-mode-hook #'my-enable-clang-format-on-save)
(add-hook 'c++-ts-mode-hook #'my-enable-clang-format-on-save)
(add-hook 'rust-mode-hook #'my-rust-lsp-setup)
(add-hook 'rust-ts-mode-hook #'my-rust-lsp-setup)
(dolist (hook '(js-mode-hook
                js-ts-mode-hook
                js-jsx-mode-hook
                typescript-mode-hook
                typescript-ts-mode-hook
                tsx-ts-mode-hook))
  (add-hook hook #'my-typescript-lsp-setup))
(add-hook 'csharp-mode-hook #'my-csharp-lsp-setup)

;; larp mode
(setq elcord-icon-base
      '"https://raw.githubusercontent.com/bramtechs/elcord/master/icons/")

(setq elcord-editor-icon
      "doomhowl_icon")

(elcord-mode 1)
(global-lsp-mode 1)
