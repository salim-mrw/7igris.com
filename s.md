USB-Rubber v1.0.1 - Academic Citation & Metadata Release
### What's New in v1.0.1
* **Academic Citation Support:** Added `CITATION.cff` metadata file to support standardized academic citations and Zenodo DOI archiving.
* **Library Overview:** Arduino library for ATmega32u4-based boards (Leonardo, Micro, Nano) allowing fast and simple USB HID keyboard emulation.

### Supported Functions
* `begin()` & `end()`: Initialize and terminate USB keyboard communication.
* `print(text)`: Send text strings as keystrokes.
* `press(key)`: Simulate specific key presses (Alphanumeric, `ENTER`, `WIN`).
