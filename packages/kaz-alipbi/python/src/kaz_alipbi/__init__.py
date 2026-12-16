"""kaz_alipbi — convert Kazakh text between Cyrillic, Latin (2021) and Tote.

Example:
    >>> import kaz_alipbi as ka
    >>> ka.cyr_to_lat("Қазақстан")
    'Qazaqstan'
    >>> ka.cyr_to_tote("Әліпби")
    'ٴالىپبي'
"""

from .core import (
    SCRIPTS,
    TOTE_EXCEPTIONS,
    add_tote_exception,
    convert,
    convert_text,
    cyr_to_lat,
    cyr_to_tote,
    detect_script,
    lat_to_cyr,
    lat_to_tote,
    tote_to_cyr,
    tote_to_lat,
)

__version__ = "0.1.0"

__all__ = [
    "SCRIPTS",
    "TOTE_EXCEPTIONS",
    "add_tote_exception",
    "convert",
    "convert_text",
    "cyr_to_lat",
    "cyr_to_tote",
    "detect_script",
    "lat_to_cyr",
    "lat_to_tote",
    "tote_to_cyr",
    "tote_to_lat",
    "__version__",
]
