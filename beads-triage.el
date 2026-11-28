;;; beads-triage.el --- Graph-aware Beads analysis views  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Dave Beckett
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Author: Dave Beckett <dave@dajobe.org>

;;; Commentary:

;; Read-only renderers for the structured analysis interfaces of `bv'.
;; Issue identifiers are buttons leading to detail buffers.

;;; Code:

(require 'button)
(require 'easymenu)
(require 'seq)
(require 'subr-x)
(require 'beads-core)
(require 'beads-list)

(declare-function beads-show "beads-show" (id &optional workspace))
(declare-function beads-menu "beads-transient" ())
(defvar beads-show-id)

(defvar beads-triage-mode-map
  (let ((map (make-sparse-keymap)))
    (set-keymap-parent map special-mode-map)
    (define-key map (kbd "g") #'beads-triage-refresh)
    (define-key map (kbd "t") #'beads-triage)
    (define-key map (kbd "p") #'beads-plan)
    (define-key map (kbd "o") #'beads-next)
    (define-key map (kbd "n") #'forward-button)
    (define-key map (kbd "N") #'backward-button)
    (define-key map (kbd "RET") #'push-button)
    (define-key map (kbd "?") #'beads-menu)
    map)
  "Keymap for `beads-triage-mode'.")

(easy-menu-define beads-triage-mode-menu beads-triage-mode-map
  "Menu for Beads analysis buffers."
  '("Beads"
    ["Refresh" beads-triage-refresh t]
    ["Triage" beads-triage t]
    ["Next recommendation" beads-next t]
    ["Plan" beads-plan t]
    "---"
    ["Next issue" forward-button t]
    ["Previous issue" backward-button t]
    ["Command menu" beads-menu t]))

(defvar-local beads-triage-kind 'triage
  "Analysis kind displayed in the current buffer.")

(defvar-local beads-triage-issue-id nil
  "Issue ID being analyzed in the current blocker chain buffer.")

(defvar-local beads-triage-data nil
  "Last successful normalized analysis response.")

(defvar-local beads-triage--busy nil
  "Non-nil while an analysis request is active.")

(define-derived-mode beads-triage-mode special-mode "Beads-Analysis"
  "Major mode for graph-aware Beads analysis."
  (setq-local revert-buffer-function
              (lambda (&rest _ignored) (beads-triage-refresh))))

(defun beads-triage--string (value)
  "Convert VALUE to a concise string."
  (cond
   ((null value) "")
   ((eq value :json-false) "no")
   ((eq value t) "yes")
   ((stringp value) value)
   ((symbolp value) (symbol-name value))
   (t (format "%s" value))))

(defun beads-triage--heading (text &optional level)
  "Insert heading TEXT at LEVEL one or two."
  (unless (bolp) (insert "\n"))
  (insert (propertize text 'face
                      (if (= (or level 1) 1)
                          '(:inherit beads-section-heading-face :height 1.2)
                        'beads-section-heading-face))
          "\n"))

(defun beads-triage--issue-action (button)
  "Open the issue associated with BUTTON."
  (beads-show (button-get button 'beads-issue-id)
              (button-get button 'beads-workspace)))

(defun beads-triage--issue-button (item)
  "Insert a navigable issue button for ITEM."
  (let ((id (beads-triage--string (beads-object-get item 'id)))
        (title (beads-triage--string (beads-object-get item 'title))))
    (insert-text-button
     (if (string-empty-p title) id (format "%s  %s" id title))
     'beads-issue-id id
     'beads-workspace beads-workspace
     'face 'beads-issue-id-face
     'follow-link t
     'help-echo (format "Open issue %s" id)
     'action #'beads-triage--issue-action)))

(defun beads-triage--insert-summary (summary)
  "Insert count and summary fields from SUMMARY."
  (when summary
    (beads-triage--heading "Overview" 2)
    (dolist (field '((open_count . "Open")
                     (actionable_count . "Actionable")
                     (blocked_count . "Blocked")
                     (in_progress_count . "In progress")
                     (not_actionable_count . "Not actionable")
                     (total_actionable . "Actionable")
                     (total_blocked . "Blocked")))
      (let ((value (beads-object-get summary (car field) :missing)))
        (unless (eq value :missing)
          (insert (format "%-17s %s\n" (concat (cdr field) ":") value)))))))

(defun beads-triage--insert-items (heading items)
  "Insert HEADING followed by issue ITEMS."
  (when items
    (beads-triage--heading heading 2)
    (dolist (item items)
      (insert "  • ")
      (beads-triage--issue-button item)
      (let ((status (beads-object-get item 'status))
            (score (beads-object-get item 'score))
            (reason (beads-object-get item 'reason))
            (reasons (beads-object-get item 'reasons)))
        (when status
          (insert (propertize
                   (format "  [%s]" (replace-regexp-in-string
                                     "_" " " (beads-triage--string status)))
                   'face 'beads-muted-face)))
        (when (numberp score)
          (insert (propertize (format "  score %.3f" score)
                              'face 'beads-muted-face)))
        (when reason
          (insert "\n      " (beads-triage--string reason)))
        (dolist (entry reasons)
          (insert "\n      "
                  (beads-triage--string
                   (if (listp entry)
                       (or (beads-object-get entry 'reason)
                           (beads-object-get entry 'message)
                           entry)
                     entry)))))
      (let ((blocked (beads-object-get item 'blocked_by))
            (unblocks (beads-object-get item 'unblocks)))
        (when blocked
          (insert "\n      blocked by "
                  (mapconcat #'beads-triage--string blocked ", ")))
        (when unblocks
          (insert "\n      unblocks "
                  (mapconcat #'beads-triage--string unblocks ", "))))
      (insert "\n"))))

(defun beads-triage--render-triage (data)
  "Render a triage DATA response."
  (let ((triage (or (beads-object-get data 'triage) data)))
    (beads-triage--heading "Beads triage")
    (beads-triage--insert-summary (beads-object-get triage 'quick_ref))
    (beads-triage--insert-items
     "Top picks" (beads-object-get (beads-object-get triage 'quick_ref) 'top_picks))
    (beads-triage--insert-items
     "Recommendations" (beads-object-get triage 'recommendations))
    (beads-triage--insert-items "Quick wins" (beads-object-get triage 'quick_wins))
    (beads-triage--insert-items
     "Blockers to clear" (beads-object-get triage 'blockers_to_clear))))

(defun beads-triage--render-track (track)
  "Render one execution TRACK."
  (let ((id (beads-triage--string (beads-object-get track 'track_id)))
        (reason (beads-object-get track 'reason)))
    (beads-triage--heading (if (string-empty-p id) "Track" id) 2)
    (when reason
      (insert (propertize (concat (beads-triage--string reason) "\n")
                          'face 'beads-muted-face)))
    (dolist (item (beads-object-get track 'items))
      (insert "  • ")
      (beads-triage--issue-button item)
      (let ((priority (beads-object-get item 'priority))
            (status (beads-object-get item 'status))
            (unblocks (beads-object-get item 'unblocks)))
        (when priority (insert (format "  P%s" priority)))
        (when status (insert (format "  [%s]" status)))
        (when unblocks
          (insert "\n      unblocks "
                  (mapconcat #'beads-triage--string unblocks ", "))))
      (insert "\n"))))

(defun beads-triage--render-plan (data)
  "Render a planning DATA response."
  (let ((plan (or (beads-object-get data 'plan) data)))
    (beads-triage--heading "Beads execution plan")
    (beads-triage--insert-summary plan)
    (dolist (track (beads-object-get plan 'tracks))
      (beads-triage--render-track track))
    (let ((summary (beads-object-get plan 'summary)))
      (when summary
        (beads-triage--heading "Plan summary" 2)
        (let ((impact (beads-object-get summary 'highest_impact))
              (reason (beads-object-get summary 'impact_reason)))
          (when impact
            (insert (format "Highest impact: %s\n" impact)))
          (when reason
            (insert (format "%s\n" reason))))))))

(defun beads-triage--render-next (data)
  "Render a robot-next DATA response."
  (beads-triage--heading "Next Beads recommendation")
  (cond
   ((beads-object-get data 'id)
    (beads-triage--insert-items "Recommended issue" (list data)))
   ((beads-object-get data 'recommendation)
    (beads-triage--insert-items
     "Recommended issue" (list (beads-object-get data 'recommendation))))
   (t
    (insert (or (beads-object-get data 'message)
                "No actionable recommendation is available")
            "\n")
    (let ((degraded (beads-object-get data 'degraded)))
      (when degraded
        (beads-triage--heading "Why" 2)
        (dolist (entry degraded)
          (insert "  • " (beads-triage--string
                          (or (beads-object-get entry 'message) entry)) "\n")
          (let ((repair (beads-object-get entry 'repair)))
            (when repair
              (insert "      " (beads-triage--string repair) "\n")))))))))

(defun beads-triage--blocker-status (blocker)
  "Return the display status for root BLOCKER."
  (let ((status (beads-object-get blocker 'status)))
    (cond
     ((equal status "in_progress") "In progress")
     ((and (equal status "open")
           (eq (beads-object-get blocker 'actionable) t)) "Ready")
     (t (capitalize (replace-regexp-in-string
                     "_" " " (or status "unknown")))))))

(defun beads-triage--render-blocker-chain (result)
  "Render a blocker chain RESULT."
  (beads-triage--heading "Why blocked?")
  (beads-triage--issue-button
   `((id . ,(beads-object-get result 'target_id))
     (title . ,(beads-object-get result 'target_title))))
  (insert "\n\n")
  (if (eq (beads-object-get result 'is_blocked) :json-false)
      (insert "No unresolved dependency blockers found.\n")
    (when (eq (beads-object-get result 'has_cycle) t)
      (insert "Dependency cycle detected.\n\n"))
    (when-let* ((roots (beads-object-get result 'root_blockers)))
      (beads-triage--heading "Root blockers" 2)
      (dolist (root roots)
        (insert "  • ")
        (beads-triage--issue-button root)
        (insert (format "  [%s]\n" (beads-triage--blocker-status root))))
      (insert "\n"))
    (beads-triage--heading "Unresolved blocker chain" 2)
    (dolist (node (beads-object-get result 'chain))
      (let ((depth (beads-object-get node 'depth 0)))
        (when (> depth 0)
          (insert "  • ")
          (beads-triage--issue-button node)
          (insert (format "  [depth %d]\n" depth)))))))

(defun beads-triage-render (kind data)
  "Render analysis DATA of KIND in the current buffer."
  (let ((inhibit-read-only t)
        (position (point))
        (result (beads-object-get data 'result)))
    (when (eq kind 'blocker-chain)
      (unless (and (beads-object-get result 'target_id)
                   (memq (beads-object-get result 'is_blocked) '(t :json-false)))
        (signal 'beads-json-error (list "Invalid bv blocker chain response"))))
    (erase-buffer)
    (pcase kind
      ('triage (beads-triage--render-triage data))
      ('plan (beads-triage--render-plan data))
      ('next (beads-triage--render-next data))
      ('blocker-chain (beads-triage--render-blocker-chain result))
      (_ (error "Unsupported Beads analysis kind: %S" kind)))
    (goto-char (min position (point-max)))))

(defun beads-triage--args ()
  "Return argv for the analysis in the current buffer."
  (pcase beads-triage-kind
    ('triage '("--robot-triage" "--brief" "--format" "json"))
    ('plan '("--robot-plan" "--format" "json"))
    ('next '("--robot-next" "--format" "json"))
    ('blocker-chain
     (list "--robot-blocker-chain" beads-triage-issue-id "--format" "json"))
    (_ (error "Unsupported Beads analysis kind: %S" beads-triage-kind))))

(defun beads-triage--set-busy (busy)
  "Set analysis BUSY indicator."
  (setq beads-triage--busy busy
        mode-line-process
        (and busy '(" " (:propertize "analyzing" face warning))))
  (force-mode-line-update))

(defun beads-triage-refresh ()
  "Refresh the current graph-aware analysis."
  (interactive)
  (unless (derived-mode-p 'beads-triage-mode)
    (user-error "This is not a Beads analysis buffer"))
  (let ((buffer (current-buffer)))
    (beads-triage--set-busy t)
    (beads-bv-async
     (beads-triage--args)
     (lambda (json)
       (beads-triage-render beads-triage-kind json)
       (setq beads-triage-data json)
       (beads-triage--set-busy nil))
     (lambda (error-data)
       (beads-triage--set-busy nil)
       (message "Beads analysis failed: %s" error-data))
     beads-workspace buffer)))

(defun beads-triage--buffer-name (kind workspace &optional id)
  "Return a buffer name for analysis KIND in WORKSPACE and optional issue ID."
  (if (eq kind 'blocker-chain)
      (format "*Beads Why blocked? %s: %s*" id (abbreviate-file-name workspace))
    (format "*Beads %s: %s*"
            (capitalize (symbol-name kind))
            (file-name-nondirectory (directory-file-name workspace)))))

(defun beads-triage--open (kind &optional workspace id)
  "Open analysis KIND for WORKSPACE and optional issue ID."
  (let* ((root (beads-workspace-root workspace))
         (buffer (get-buffer-create (beads-triage--buffer-name kind root id))))
    (with-current-buffer buffer
      (unless (derived-mode-p 'beads-triage-mode)
        (beads-triage-mode))
      (setq-local beads-workspace root)
      (setq-local beads-triage-kind kind)
      (setq-local beads-triage-issue-id id)
      (beads-watch-workspace #'beads-triage-refresh)
      (beads-triage-refresh))
    (pop-to-buffer buffer)
    buffer))

;;;###autoload
(defun beads-triage (&optional workspace)
  "Open graph-aware triage for WORKSPACE."
  (interactive)
  (beads-triage--open 'triage (or workspace beads-workspace)))

;;;###autoload
(defun beads-plan (&optional workspace)
  "Open the dependency-aware execution plan for WORKSPACE."
  (interactive)
  (beads-triage--open 'plan (or workspace beads-workspace)))

;;;###autoload
(defun beads-next (&optional workspace)
  "Open the single top recommendation for WORKSPACE."
  (interactive)
  (beads-triage--open 'next (or workspace beads-workspace)))

;;;###autoload
(defun beads-why-blocked (id &optional workspace)
  "Explain why issue ID is blocked in WORKSPACE.
Interactively, use the issue at point in a list or the displayed detail issue."
  (interactive
   (list (cond
          ((derived-mode-p 'beads-list-mode) (beads-list-current-id))
          ((derived-mode-p 'beads-show-mode) beads-show-id))))
  (unless (and (stringp id) (not (string-empty-p id)))
    (user-error "Select an issue in a Beads list or detail buffer"))
  (beads-triage--open 'blocker-chain workspace id))

(provide 'beads-triage)
;;; beads-triage.el ends here
