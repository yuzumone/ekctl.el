;;; ekctl.el --- Emacs wrapper for ekctl command-line tool -*- lexical-binding: t -*-

;; Copyright (C) 2026 yuzumone

;; Author: yuzumone
;; Keywords: calendar, reminders, eventkit, macos

;; This file is not part of GNU Emacs.

;;; Commentary:
;; An Emacs Lisp wrapper for the `ekctl` command-line tool, enabling
;; interaction with macOS Calendar and Reminders via EventKit.

;;; Code:

(require 'cl-lib)
(require 'iso8601)
(require 'json)
(require 'org)

(defconst ekctl-version "0.0.1"
  "Current version of ekctl.el.")

(defgroup ekctl nil
  "Customization group for ekctl.el."
  :tag "ekctl"
  :group 'org)

(defcustom ekctl-program "ekctl"
  "Path to the ekctl executable."
  :type 'string
  :group 'ekctl)

(defcustom ekctl-calendar-id nil
  "Default calendar ID(s) to use for event-related commands.
Can be a string (single calendar ID), a list of strings (multiple IDs),
or nil to indicate no default (prompt elsewhere)."
  :type '(choice
          string
          (repeat :tag "Multiple calendar IDs" string)
          (const :tag "No default" nil))
  :group 'ekctl)

(defun ekctl--run-command (args)
  "Run the `ekctl` command with ARGS and return the raw output string.
ARGS should be a list of strings, e.g., '(\"list\" \"calendars\")."
  (let* ((command (concat ekctl-program " " (mapconcat #'shell-quote-argument args " ")))
         (output (shell-command-to-string command)))
    (if (string-empty-p output)
        (error "ekctl command returned no output or failed: %s" command)
      output)))

(defun ekctl--parse-json-output (json-string)
  "Parse JSON-STRING output from `ekctl` and return an Elisp object.
Signals an error if the JSON indicates a failure status."
  (let ((parsed-data (json-parse-string json-string :object-type 'hash-table)))
    (when (equal (gethash "status" parsed-data) "error")
      (error "ekctl error: %s" (gethash "error" parsed-data)))
    parsed-data))

(defun ekctl-list-events (&optional from to)
  "Return a list of event objects in the specified date range.

If FROM and TO are not provided, defaults to a 2-week window centered
around now (one week ago to one week from now). FROM and TO are ISO8601
UTC strings (e.g., \"2026-03-10T00:00:00Z\").

If `ekctl-calendar-id' is a string, fetch that calendar.
If it's a list of strings, fetch all and concatenate the events.

Return value: a **list** of event objects (hash-tables), aggregated across calendars."
  (interactive)
  (unless ekctl-calendar-id
    (error "No default calendar ID set. Please set `ekctl-calendar-id'."))

  (let* ((calendar-ids
          (cond
           ((stringp ekctl-calendar-id)
            (list ekctl-calendar-id))
           ((and (listp ekctl-calendar-id)
                 (> (length ekctl-calendar-id) 0))
            ekctl-calendar-id)
           (t
            (error "Invalid `ekctl-calendar-id': %S"
                   ekctl-calendar-id))))
         (from-date (or from
                        (format-time-string
                         "%Y-%m-%dT%H:%M:%SZ"
                         (time-subtract (current-time)
                                        (seconds-to-time (* 7 24 60 60)))
                         t)))
         (to-date (or to
                      (format-time-string
                       "%Y-%m-%dT%H:%M:%SZ"
                       (time-add (current-time)
                                 (seconds-to-time (* 7 24 60 60)))
                       t))))
    (apply #'nconc
           (mapcar
            (lambda (cal-id)
              (let* ((args (list "list" "events"
                                 "--calendar" cal-id
                                 "--from" from-date
                                 "--to"   to-date))
                     (output (ekctl--run-command args))
                     (data   (ekctl--parse-json-output output))
                     (ev     (and data (gethash "events" data))))
                (cond
                 ((vectorp ev) (append ev nil))
                 ((listp ev)   ev)
                 (t            nil))))
            calendar-ids))))

(defun ekctl-calendars-diary ()
  "Return a list of agenda lines from ekctl for the current diary date.
%%(ekctl-calendars-diary)"
  (with-no-warnings (defvar date))
  (let* ((day (nth 1 date))
         (month (nth 0 date))
         (year (nth 2 date))
         (from-time (encode-time 0 0 0 day month year))
         (to-time   (encode-time 59 59 23 day month year))
         (from-str  (format-time-string "%Y-%m-%dT%H:%M:%SZ" from-time t))
         (to-str    (format-time-string "%Y-%m-%dT%H:%M:%SZ" to-time   t))
         (events (ekctl-list-events from-str to-str)))
    (when (and events (> (length events) 0))
      (mapcar
       (lambda (event)
         (let* ((title      (or (gethash "title" event) ""))
                (start-s    (gethash "startDate" event))
                (end-s      (gethash "endDate" event))
                (is-all-day (gethash "allDay" event)))
           (if (and is-all-day
                    (not (eq is-all-day json-false))
                    (not (eq is-all-day :false)))
               (let* ((start-t   (parse-iso8601-time-string start-s))
                      (end-t     (parse-iso8601-time-string end-s))
                      (start-mid (encode-time 0 0 0
                                              (string-to-number (format-time-string "%d" start-t))
                                              (string-to-number (format-time-string "%m" start-t))
                                              (string-to-number (format-time-string "%Y" start-t))))
                      (end-mid   (encode-time 0 0 0
                                              (string-to-number (format-time-string "%d" end-t))
                                              (string-to-number (format-time-string "%m" end-t))
                                              (string-to-number (format-time-string "%Y" end-t))))
                      (cur-mid   (encode-time 0 0 0 day month year))
                      (total (max 1 (1+ (floor (/ (float-time (time-subtract end-mid start-mid)) 86400.0)))))
                      (pos (when (and (not (time-less-p cur-mid start-mid))
                                      (not (time-less-p end-mid cur-mid)))
                             (1+ (floor (/ (float-time (time-subtract cur-mid start-mid)) 86400.0))))))
                 (if (and total pos (> total 1))
                     (format "(%d/%d): %s" pos total title)
                   title))
             (let* ((start-t  (parse-iso8601-time-string start-s))
                    (end-t    (parse-iso8601-time-string end-s))
                    (start-hm (format-time-string "%H:%M" start-t))
                    (end-hm   (format-time-string "%H:%M" end-t)))
               (format "%s-%s %s" start-hm end-hm title)))))
       events))))

(provide 'ekctl)
;;; ekctl.el ends here
