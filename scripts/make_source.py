#!/usr/bin/env python3
"""Adds a version to apps.json, the listing that sideloading apps read.

usage: make_source.py OWNER/REPO OUTPUT_FOLDER Atelier.ipa "What's new" [YYYY-MM-DD]
Keeps the versions already listed in OUTPUT_FOLDER/apps.json and adds the new one on top.
"""
import datetime, hashlib, json, pathlib, plistlib, re, sys, zipfile

APP = {
    "name": "Atelier",
    "developerName": "Atelier",
    "subtitle": "Outfits from the clothes you own.",
    "localizedDescription": "Scan your clothes, and Atelier puts outfits together from what you already own.\n\nFree, with no account and no ads. Your photos and wardrobe stay on your phone.\n\nThis is an early test version. The widget needs an install through SideStore or AltStore, because LiveContainer can't run widgets.",
    "tintColor": "24406F",
    "category": "lifestyle",
}


def read_ipa(path):
    with zipfile.ZipFile(path) as z:
        main = next(n for n in z.namelist() if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", n))
        info = plistlib.loads(z.read(main))
        binary = z.read(main.replace("Info.plist", info["CFBundleExecutable"]))
    signed = re.search(rb"<\?xml[^\0]*?application-groups[^\0]*?</plist>", binary)
    return {
        "info": info,
        "entitlements": sorted(plistlib.loads(signed.group(0))) if signed else [],
        "privacy": {k: v for k, v in sorted(info.items()) if k.endswith("UsageDescription")},
        "size": path.stat().st_size,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


def make_source(repo, ipa, notes, date, previous):
    raw, page = f"https://raw.githubusercontent.com/{repo}/main", f"https://github.com/{repo}"
    info = ipa["info"]
    number = info["CFBundleShortVersionString"]
    version = {
        "version": number, "buildVersion": info["CFBundleVersion"], "date": date, "localizedDescription": notes,
        "downloadURL": f"{page}/releases/download/v{number}/Atelier.ipa",
        "size": ipa["size"], "sha256": ipa["sha256"], "minOSVersion": info["MinimumOSVersion"],
    }
    versions = [version] + [v for v in previous if v["version"] != number]
    # The top-level copies of the newest version are for older apps that don't read "versions".
    app = {**APP, "bundleIdentifier": info["CFBundleIdentifier"], "iconURL": f"{raw}/icon.png", "screenshots": [], "screenshotURLs": [],
           "versions": versions, "version": number, "versionDate": date, "versionDescription": notes,
           "downloadURL": version["downloadURL"], "size": version["size"],
           "appPermissions": {"entitlements": ipa["entitlements"], "privacy": ipa["privacy"]}}
    return {"name": "Atelier", "identifier": "app.atelier.source", "subtitle": APP["subtitle"], "description": "Updates for Atelier.",
            "sourceURL": f"{raw}/apps.json", "iconURL": f"{raw}/icon.png", "website": page, "tintColor": APP["tintColor"],
            "featuredApps": [app["bundleIdentifier"]], "apps": [app], "news": []}


def main():
    repo, out, path, notes = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3]), sys.argv[4]
    date = sys.argv[5] if len(sys.argv) > 5 else datetime.date.today().isoformat()
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repo):
        sys.exit("The repository must look like owner/name")
    out.mkdir(parents=True, exist_ok=True)
    listing = out / "apps.json"
    previous = json.loads(listing.read_text())["apps"][0]["versions"] if listing.exists() else []
    source = make_source(repo, read_ipa(path), notes, date, previous)
    listing.write_text(json.dumps(source, indent=2, ensure_ascii=False) + "\n")
    print(f"Listed {source['apps'][0]['version']}, {len(source['apps'][0]['versions'])} version(s)")


if __name__ == "__main__":
    main()
