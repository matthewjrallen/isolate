"""Validate a generated item, then retain recent entries from a verified feed."""

import re
import sys
import xml.etree.ElementTree as ET


SPARKLE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", SPARKLE)


def sparkle(name):
    return f"{{{SPARKLE}}}{name}"


def version(value):
    if value is None or not re.fullmatch(r"\d+\.\d+\.\d+", value):
        raise ValueError("Expected a stable semantic version")
    return tuple(map(int, value.split(".")))


def item_version(item):
    build = item.findtext(sparkle("version"), "")
    if not re.fullmatch(r"[1-9]\d*", build) or item.find(sparkle("channel")) is not None:
        raise ValueError("Expected a positive build number in the stable channel")
    return int(build), version(item.findtext(sparkle("shortVersionString")))


def channel(tree):
    root = tree.getroot()
    if root.tag != "rss" or len(root.findall("channel")) != 1:
        raise ValueError("Invalid appcast")
    return root.find("channel")


def main():
    generated, previous, output, url, length, signature, build, display, minimum = sys.argv[1:]
    tree = ET.parse(generated)
    feed = channel(tree)
    items = feed.findall("item")
    if len(items) != 1 or item_version(items[0]) != (int(build), version(display)):
        raise ValueError("Generated appcast must contain the packaged version")
    newest = items[0]
    enclosure = newest.find("enclosure")
    required = {"url": url, "length": length, sparkle("edSignature"): signature}
    if enclosure is None or any(enclosure.get(key) != value for key, value in required.items()):
        raise ValueError("Appcast enclosure differs from the signed ZIP")
    if not newest.findtext("description") or newest.find(sparkle("deltas")) is not None:
        raise ValueError("Expected embedded release notes and a full archive")

    min_parts = minimum.split(".")
    if len(min_parts) > 3 or not all(part.isdigit() for part in min_parts):
        raise ValueError("Invalid minimum macOS version")
    operating_system = newest.find(sparkle("minimumSystemVersion"))
    if operating_system is None:
        operating_system = ET.SubElement(newest, sparkle("minimumSystemVersion"))
    operating_system.text = ".".join(min_parts + ["0"] * (3 - len(min_parts)))

    if previous:
        old_items = channel(ET.parse(previous)).findall("item")
        last_build, last_display = item_version(newest)
        for item in old_items:
            old_build, old_display = item_version(item)
            if (old_build, old_display) == (last_build, last_display):
                old_archive = item.find("enclosure")
                if old_archive is None or any(old_archive.get(key) != value for key, value in required.items()):
                    raise ValueError("This version already advertises a different signed archive")
                # A retry may verify and reuse the already published feed unchanged.
                print("current")
                return
            if old_build >= last_build or old_display >= last_display:
                raise ValueError("Release build numbers and versions must increase")
            last_build, last_display = old_build, old_display
        for item in old_items[:4]:
            feed.append(item)

    ET.indent(tree)
    tree.write(output, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, ET.ParseError) as error:
        sys.exit(f"Isolate appcast: {error}")
