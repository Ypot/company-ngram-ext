;;; company-ngram-ext.el --- N-gram based completion with multi-extension support  -*- lexical-binding: t; -*-

;; Author: Ypot <ypot@publik.slmail.me>
;; URL: https://github.com/Ypot/company-ngram-ext
;; Version: 0.0.1
;; Package-Requires: ((cl-lib "0.5") (company "0.8.0"))
;; License: GPL-3.0

;;; Commentary:

;; company-ngram-ext is a fork of company-ngram that adds support for
;; multiple file extensions in the corpus directory.  This allows using
;; .org, .md, .txt, or any other text file as corpus sources.
;;
;; Usage in init.el:
;;
;;   (add-to-list 'load-path "/path/to/company-ngram-ext/")
;;   (with-eval-after-load 'company-ngram-ext
;;     (setq company-ngram-ext-data-dir "~/mi-corpus/")
;;     (setq company-ngram-ext-extensions '(".org" ".txt" ".md"))
;;     (company-ngram-ext-init)
;;     (cons 'company-ngram-ext-backend company-backends))
;;
;;   (require 'company-ngram-ext nil t)

;;; Code:

(require 'cl-lib)
(require 'company)
(require 'json)

(defgroup company-ngram-ext nil
  "N-gram based completion with multi-extension support"
  :group 'company-ngram-ext
  :prefix "company-ngram-ext-")


;;; Customization

(defcustom company-ngram-ext-python "python3"
  "Path to Python executable"
  :type 'string
  :group 'company-ngram-ext)

(defcustom company-ngram-ext-n 5
  "Maximum N of N-gram"
  :type 'integer
  :group 'company-ngram-ext)

(defcustom company-ngram-ext-n-out-max 10000
  "Maximum number of candidates"
  :type 'integer
  :group 'company-ngram-ext)

(defcustom company-ngram-ext-sleep-for 0.01
  "Time interval (s) to check completeness of output."
  :type 'float
  :group 'company-ngram-ext)

(defcustom company-ngram-ext-timeout 0.2
  "Timeout to wait for output from the server"
  :type 'float
  :group 'company-ngram-ext)

(defcustom company-ngram-ext-data-dir "~/data/ngram"
  "Directory containing corpus files"
  :type 'string
  :group 'company-ngram-ext)

(defcustom company-ngram-ext-extensions '(".txt")
  "List of file extensions to include in corpus.
Each extension should include the dot, e.g. '(\".org\" \".txt\" \".md\")"
  :type '(repeat string)
  :group 'company-ngram-ext)


;;; Backend

(defvar company-ngram-ext--candidates nil)
(defvar company-ngram-ext--prev-words nil)

(defun company-ngram-ext-backend (command &optional arg &rest ignored)
  "Company backend for ngram-based completion.
Works like company-ngram but supports multiple file extensions."
  (interactive (list 'interactive))
  (cl-case command
    (interactive (company-begin-backend 'company-ngram-ext-backend))
    (prefix (company-ngram-ext--prefix))
    (candidates (get-text-property 0 :candidates arg))
    (annotation (concat " " (get-text-property 0 :ann arg)))
    (sorted t)
    (no-cache t)))

(defun company-ngram-ext--prefix ()
  (let* ((p2 (point))
         (p1 (max (- p2 (* 30 company-ngram-ext-n)) 1))
         (s (buffer-substring p1 p2))
         (l (split-string s))
         (is-suffix-space (string-suffix-p " " s))
         (words
          (if is-suffix-space
              (last l (1- company-ngram-ext-n))
            (last (butlast l) (1- company-ngram-ext-n))))
         (pre (if is-suffix-space
                  " "
                (car (last l)))))
    (unless (equal words company-ngram-ext--prev-words)
      (setq company-ngram-ext--candidates
            (mapcar (lambda (c)
                      (let ((w (concat " " (car c))))
                        (put-text-property
                         0 2 :ann
                         (cadr c)
                         w)
                        w))
                    (company-ngram-ext-query words)))
      (setq company-ngram-ext--prev-words words))
    (let ((candidates (all-completions
                       pre
                       (if is-suffix-space
                           company-ngram-ext--candidates
                         (mapcar (lambda (w)
                                   (substring w 1))
                                 company-ngram-ext--candidates)))))
      (when candidates
        (put-text-property 0 1 :candidates candidates pre)
        (cons pre t)))))


;;; Process Management

(defvar company-ngram-ext-process nil)

(defun company-ngram-ext-init ()
  "Initialize the ngram process with configured extensions."
  (company-ngram-ext--init
   company-ngram-ext-python
   company-ngram-ext-n
   company-ngram-ext-data-dir
   company-ngram-ext-extensions))

(defun company-ngram-ext--init (python n dir extensions)
  (condition-case nil
      (kill-process company-ngram-ext-process)
    (error nil))
  (condition-case nil
      (when (and (process-buffer company-ngram-ext-process)
                 (buffer-live-p (process-buffer company-ngram-ext-process)))
        (with-current-buffer (process-buffer company-ngram-ext-process)
          (let ((kill-buffer-query-functions
                 (remove 'process-kill-buffer-query-function
                         kill-buffer-query-functions)))
            (kill-buffer))))
    (error nil))
  (setq company-ngram-ext-process
        (company-ngram-ext---init python n dir extensions))
  (with-current-buffer (process-buffer company-ngram-ext-process)
    (buffer-disable-undo)
    (erase-buffer)
    (insert "\n\n")))

(defun company-ngram-ext---init (python n dir extensions)
  (let* ((script-dir (file-name-directory load-file-name))
         (script-path (expand-file-name "company-ngram-ext.py" script-dir))
         (ext-str (mapconcat 'identity extensions ","))
         (process-connection-type nil)
         (process-adaptive-read-buffering t))
    (start-process "company-ngram-ext"
                   (generate-new-buffer-name "*company-ngram-ext*")
                   python
                   script-path
                   (format "%d" n)
                   (expand-file-name dir)
                   ext-str)))

(defun company-ngram-ext-query (words)
  (company-ngram-ext--query company-ngram-ext-process
                           company-ngram-ext-n-out-max
                           company-ngram-ext-timeout
                           words))

(defun company-ngram-ext--query (process n-out-max timeout words)
  (with-current-buffer (process-buffer process)
    (with-local-quit
      (company-ngram-ext-wait (* 2 timeout))
      (erase-buffer)
      (process-send-string process
                           (concat (format "%d\t%e\t" n-out-max timeout)
                                   (mapconcat 'identity words "\t")
                                   "\n"))
      (accept-process-output process))
    (company-ngram-ext-wait (* 2 timeout))
    (company-ngram-ext-get-plain)))

(defun company-ngram-ext-command (command)
  "Send a command to the ngram process.
Available commands: save_cache"
  (with-local-quit
    (process-send-string company-ngram-ext-process
                         (concat "command " command "\n"))))

(defun company-ngram-ext-get-plain ()
  (cl-delete-if-not 'cdr
                    (mapcar (lambda (l) (split-string l "\t" t))
                            (split-string (buffer-string) "\n" t))))

(defun company-ngram-ext-wait (l)
  (let ((i (1+ (ceiling (/ l company-ngram-ext-sleep-for)))))
    (while (and (not (company-ngram-ext-ok-p)) (> i 0))
      (sleep-for company-ngram-ext-sleep-for)
      (cl-decf i))))

(defun company-ngram-ext-ok-p ()
  (let ((pmax (point-max)))
    (equal (buffer-substring (max (- pmax 2) 1)
                            pmax)
           "\n\n")))


;;; Minor Mode Helpers

;;;###autoload
(defun turn-on-company-ngram-ext ()
  "Enable company-ngram-ext for the current buffer."
  (interactive)
  (set (make-local-variable 'company-backends)
       (cons 'company-ngram-ext-backend company-backends)))

;;;###autoload
(defun turn-off-company-ngram-ext ()
  "Disable company-ngram-ext for the current buffer."
  (interactive)
  (set (make-local-variable 'company-backends)
       (remove 'company-ngram-ext-backend company-backends)))

(provide 'company-ngram-ext)

;;; company-ngram-ext.el ends here
