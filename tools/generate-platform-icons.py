#!/usr/bin/env python3
"""Explicit offline artwork refresh; not invoked by any build or CI.

Requires Inkscape and Pillow. The existing approved SVG emblem and dual
wordmarks are the complete source; no new brand or platform-specific drawing.
"""
from copy import deepcopy
import json
from pathlib import Path
import subprocess
import tempfile
from xml.etree import ElementTree as ET
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "ios/PlatformPilot/Assets"
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)
def tag(name):
    return f"{{{NS}}}{name}"

source = ET.parse(ROOT / "docs/app-icon.svg").getroot()
defs = source.find(tag("defs"))
ring = source.find(tag("circle"))
tree = source.findall(tag("g"))
assert defs is not None and ring is not None and len(tree) == 3
info = {"author": "xcode", "version": 1}

def contents(path, **fields):
    path.mkdir(parents=True, exist_ok=True)
    (path / "Contents.json").write_text(json.dumps({**fields, "info": info}, indent=2) + "\n")

def canvas(width, height):
    svg = ET.Element(tag("svg"), {"width": str(width), "height": str(height),
                                   "viewBox": f"0 0 {width} {height}"})
    svg.append(deepcopy(defs))
    return svg

def emblem(svg, center_x, center_y, side, part):
    # Identical vector artwork, uniformly scaled in one foreground/back frame.
    group = ET.SubElement(svg, tag("g"), {"transform": f"translate({center_x} {center_y}) scale({side/1024}) translate(-512 -512)"})
    if part in ("whole", "back"):
        group.append(deepcopy(ring))
    if part in ("whole", "front"):
        for element in tree:
            group.append(deepcopy(element))

def background(svg, width, height):
    ET.SubElement(svg, tag("rect"), {"width": str(width), "height": str(height), "fill": "url(#sky)"})

def render(svg, path, opaque):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="pancha-icon-") as temp:
        source_path, raster = Path(temp) / "icon.svg", Path(temp) / "icon.png"
        ET.ElementTree(svg).write(source_path, encoding="utf-8", xml_declaration=True)
        subprocess.run(["inkscape", str(source_path), "--export-type=png", "--export-png-use-dithering=false",
                        f"--export-filename={raster}"], check=True, stdout=subprocess.DEVNULL)
        with Image.open(raster) as image:
            image = image.convert("RGBA")
            if opaque:
                assert image.getchannel("A").getextrema() == (255, 255)
                image = image.convert("RGB")
            else:
                assert image.getchannel("A").getextrema() == (0, 255)
            image.save(path, optimize=True)

def icon(path, width, height, part="whole", safe_scale=1.0):
    svg = canvas(width, height)
    if part != "front":
        background(svg, width, height)
    emblem(svg, width/2, height/2, min(width, height)*safe_scale, part)
    render(svg, path, part != "front")

def wordmark(svg, script, center_x, y, width):
    original = ET.parse(ROOT / f"ios/Brand/wordmark-{script}-dark.svg").getroot()
    _, _, w, h = map(float, original.get("viewBox").split())
    original.set("x", str(center_x-width/2))
    original.set("y", str(y))
    original.set("width", str(width))
    original.set("height", str(width*h/w))
    svg.append(original)

def shelf(path, width, height):
    svg = canvas(width, height)
    background(svg, width, height)
    # Keep both designs inside a shared centered 1920-point safe layout;
    # wide variant has more breathing room, not stretched type or cropped tree.
    scale = height / 720
    midpoint = width / 2
    emblem(svg, midpoint-480*scale, height/2, 620*scale, "whole")
    wordmark(svg, "roman", midpoint+212*scale, 238*scale, 760*scale)
    wordmark(svg, "devanagari", midpoint+212*scale, 440*scale, 330*scale)
    render(svg, path, True)

mac = ASSETS / "PanchaTarkaMac.xcassets"
contents(mac)
mac_set = mac / "PanchaMacIcon.appiconset"
images = []
for size in (16, 32, 128, 256, 512):
    for scale in (1, 2):
        pixels = size * scale
        name = f"icon-{pixels}.png"
        images.append({"filename": name, "idiom": "mac", "size": f"{size}x{size}", "scale": f"{scale}x"})
        icon(mac_set / name, pixels, pixels)
contents(mac_set, images=images)

watch = ASSETS / "PanchaTarkaWatch.xcassets"
contents(watch)
watch_set = watch / "PanchaWatchIcon.appiconset"
contents(watch_set, images=[{"filename":"icon-1024.png", "idiom":"universal", "platform":"watchos", "size":"1024x1024"}])
icon(watch_set / "icon-1024.png", 1024, 1024, safe_scale=.94)

def layered(parent, layer_extension, idiom, sizes, safe):
    contents(parent, layers=[{"filename": "Front."+layer_extension}, {"filename": "Back."+layer_extension}])
    for name, part in (("Front", "front"), ("Back","back")):
        layer = parent / (name+"."+layer_extension)
        contents(layer)
        image_set = layer / "Content.imageset"
        images = []
        for width,height,scale in sizes:
            filename = f"{part}@{scale}x.png"
            images.append({"filename":filename, "idiom":idiom, "scale":f"{scale}x"})
            icon(image_set / filename, width,height,part,safe)
        contents(image_set,images=images)

vision = ASSETS / "PanchaTarkaVision.xcassets"
contents(vision)
layered(vision / "PanchaVisionIcon.solidimagestack", "solidimagestacklayer", "vision", [(1024,1024,2)], .90)

tv = ASSETS / "PanchaTarkaTV.xcassets"
contents(tv)
brand = tv / "PanchaTVIcon.brandassets"
contents(brand, assets=[
    {"filename":"App Icon - App Store.imagestack","idiom":"tv","role":"primary-app-icon","size":"1280x768"},
    {"filename":"App Icon.imagestack","idiom":"tv","role":"primary-app-icon","size":"400x240"},
    {"filename":"Top Shelf Image Wide.imageset","idiom":"tv","role":"top-shelf-image-wide","size":"2320x720"},
    {"filename":"Top Shelf Image.imageset","idiom":"tv","role":"top-shelf-image","size":"1920x720"},
])
layered(brand / "App Icon - App Store.imagestack", "imagestacklayer", "tv", [(1280,768,1)], 1.04)
layered(brand / "App Icon.imagestack", "imagestacklayer", "tv", [(400,240,1),(800,480,2)], 1.04)
for name,width in (("Top Shelf Image",1920),("Top Shelf Image Wide",2320)):
    image_set = brand / (name + ".imageset")
    images = []
    for scale in (1,2):
        filename = f"shelf@{scale}x.png"
        images.append({"filename":filename,"idiom":"tv","scale":f"{scale}x"})
        shelf(image_set / filename, width*scale, 720*scale)
    contents(image_set, images=images)
