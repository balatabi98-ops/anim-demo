"""Command line: python -m kaz_alipbi --to lat "Қазақстан"

Reads standard input when no text is given.
"""

import argparse
import sys

from . import SCRIPTS, __version__, convert


def main(argv=None):
    parser = argparse.ArgumentParser(
        prog="kaz-alipbi",
        description="Kazakh script converter: cyr (Cyrillic), lat (Latin 2021), tote (Arabic-based).",
    )
    parser.add_argument("text", nargs="*", help="text to convert (default: read stdin)")
    parser.add_argument("--from", dest="src", default="auto",
                        choices=("auto",) + SCRIPTS, help="source script (default: auto)")
    parser.add_argument("--to", dest="dst", required=True, choices=SCRIPTS,
                        help="target script")
    parser.add_argument("--version", action="version", version=__version__)
    args = parser.parse_args(argv)
    text = " ".join(args.text) if args.text else sys.stdin.read()
    result = convert(text, args.src, args.dst)
    sys.stdout.write(result)
    if args.text:
        sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
