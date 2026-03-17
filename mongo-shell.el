;;; mongo-shell.el --- Description -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2026 Michal Buczko
;;
;; Created: March 14, 2026
;; Modified: March 14, 2026
;; Version: 0.0.1
;; Keywords: data extensions mongodb
;; Homepage: https://github.com/mbuczko/mongo-shell
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Description
;;
;;; Code:
(require 'cl-lib)
(require 'auth-source)

(defvar mongo-shell-buffer-name "*mongosh*")
(defvar mongo-shell-process nil)
(defvar mongo-shell-prompt-regexp "^[^>]+> $"
  "Regexp matching the mongosh prompt, e.g. `rs0 [direct: primary] sandbox>`.")

(defvar mongo-shell-default-url "mongodb://localhost:27017")
(defvar mongo-shell-default-timeout 30)

(define-derived-mode mongo-shell-mode js-mode "mongo-shell"
  "Major mode for mongosh blocks, derived from `js-mode`.")

(defun mongo-shell-start (&optional connection-string)
  "Start a mongosh comint process if one is not already running.
CONNECTION-STRING defaults to a local direct connection at port 27017.
When called interactively, prompts for the connection string."
  (interactive "sMongoDB connection string: ")
  (let ((conn (or (and (not (equal (or connection-string "") "")) connection-string)
                  mongo-shell-default-url)))
    (unless (and mongo-shell-process
                 (process-live-p mongo-shell-process))
      (make-comint "mongosh" "mongosh" nil conn)
      (setq mongo-shell-process (get-buffer-process "*mongosh*"))
      (message "mongosh started"))))

(defun mongo-shell-connect ()
  "Start mongosh by selecting a connection string from authinfo.
Entries must use port `mongodb', e.g.:
  machine dev-rw password mongodb://dev-host/db port mongodb"
  (interactive)
  (let* ((all-entries (auth-source-search :max 100))
         (entries (cl-remove-if-not
                   (lambda (e) (equal (plist-get e :port) "mongodb"))
                   all-entries))
         (_ (unless entries (user-error "No mongodb entries found in authinfo")))
         (choices (mapcar (lambda (e) (plist-get e :host)) entries))
         (choice (completing-read "MongoDB connection: " choices nil t))
         (entry (cl-find choice entries :key (lambda (e) (plist-get e :host)) :test #'equal))
         (secret (plist-get entry :secret))
         (conn (if (functionp secret) (funcall secret) secret)))
    (when (and mongo-shell-process (process-live-p mongo-shell-process))
      (delete-process mongo-shell-process)
      (setq mongo-shell-process nil))
    (make-comint "mongosh" "mongosh" nil conn)
    (setq mongo-shell-process (get-buffer-process "*mongosh*"))
    (message "mongosh started: %s" choice)))

(defun mongo-shell-send (query)
  "Send QUERY string to the running mongosh process."
  (unless (and mongo-shell-process
               (process-live-p mongo-shell-process))
    (user-error "No mongosh session running. Call mongo-shell-start first"))
  (process-send-string mongo-shell-process (concat query "\n")))

(defun mongo-shell-eval-sync (query &optional timeout)
  "Evaluate QUERY in the mongosh process and return the output as a string.
Starts the shell if not already running. Waits up to TIMEOUT seconds
(default 10) for a prompt to appear before returning."
  (mongo-shell-start)
  (let* ((out-buffer (get-buffer-create " *mongosh-out*"))
         (deadline (+ (float-time) (or timeout mongo-shell-default-timeout))))
    (with-current-buffer out-buffer (erase-buffer))

    (let ((orig-filter (process-filter mongo-shell-process)))
      (set-process-filter
       mongo-shell-process
       (lambda (proc string)
         (with-current-buffer out-buffer (insert string))
         (funcall orig-filter proc string)))
      (process-send-string mongo-shell-process (concat "\n" query "\n"))

      ;; Wait until a prompt appears at the end of output
      (while (and (< (float-time) deadline)
                  (not (with-current-buffer out-buffer
                         (goto-char (point-max))
                         (re-search-backward mongo-shell-prompt-regexp nil t))))
        (sleep-for 0.05))
      (set-process-filter mongo-shell-process orig-filter))

    (with-current-buffer out-buffer
      (let ((lines (split-string (buffer-string) "\n")))
        (string-trim
         (replace-regexp-in-string "\r" ""
                                   (mapconcat #'identity
                                              (cl-remove-if
                                               (lambda (line)
                                                 (or (string-match-p "^|" line)
                                                     (string-match-p "^[^>]+> " line)))
                                               (cdr lines)) ; skip first line (initial prompt from prepended \n)
                                              "\n")))))))

(defun org-babel-execute:mongosh (body params)
  (mongo-shell-eval-sync body))

(provide 'mongo-shell)
;;; mongo-shell.el ends here
