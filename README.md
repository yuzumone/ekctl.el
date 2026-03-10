# ekctl.el

`ekctl.el` is an Emacs Lisp package that bridges the power of Apple's EventKit framework with the flexibility of Emacs' Org Agenda. It allows you to seamlessly access and display your macOS calendar events directly within your Org Agenda, enhancing your productivity by keeping all your time-sensitive information in one place.

## Requirements

To use `ekctl.el`, you need to grant Emacs the necessary permissions to access your calendar data on macOS.

1.  **Install `ekctl`:**
     Please install ekctl using the following link as a reference:  
     https://github.com/schappim/ekctl  
     Thanks to schappim for their work on a package that inspired this!

2.  **Grant Calendar Access in `Info.plist`:**
    You must add the `NSCalendarsUsageDescription` key to Emacs' `Info.plist` file. This provides a user-friendly message explaining why Emacs needs calendar access.

    Append the following to `/Applications/Emacs.app/Contents/Info.plist` (or the appropriate path for your Emacs installation):

    ```xml
    <key>NSCalendarsUsageDescription</key>
    <string>Emacs requires access to your calendar to execute external tools that read or manage calendar events.</string>
    ```

3.  **Resigning Emacs (if necessary):**
    In some cases, especially after modifying `Info.plist`, you might need to re-sign the Emacs application to ensure it's trusted by macOS. Run the following command in your terminal:

    ```bash
    codesign --force --deep --sign - /Applications/Emacs.app
    ```
    Replace `/Applications/Emacs.app` with the actual path to your Emacs application if it differs.

## Installation

```lisp
(use-package ekctl
  :ensure t
  :vc (:url "https://github.com/yuzumone/ekctl.el" :rev :newest)
  :config
  (setopt ekctl-calendar-id '("xxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx")))
```

## Usage Examples

To display your calendar events as diary entries in your Org Agenda, add the following to your Org file.

```org
%%(ekctl-calendars-diary)
```

## License

This project is licensed under the MIT License.
