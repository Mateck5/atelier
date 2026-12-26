"""Scores fashion recognition models on product photos, or converts one for iPhone.

  fashion_model.py score   <model>
  fashion_model.py convert <model> <output folder>
"""
import collections, json, math, pathlib, sys
import torch

MODELS = {"fashion-clip": "patrickjohncyh/fashion-clip", "fashion-siglip": "Marqo/marqo-fashionSigLIP"}
# Keys match ClothingType in the app.
WORDS = {
    "tee": ["short-sleeve t-shirt", "crew neck tee"],
    "vNeck": ["v-neck t-shirt"],
    "graphicTee": ["t-shirt with a large printed graphic"],
    "longSleeve": ["long-sleeve t-shirt"],
    "henley": ["henley shirt with a buttoned placket and no collar"],
    "polo": ["polo shirt with a collar and short sleeves"],
    "tankTop": ["tank top"],
    "shirt": ["button-up shirt with a collar", "dress shirt"],
    "shortSleeveShirt": ["short-sleeve button-up shirt"],
    "flannel": ["plaid flannel shirt"],
    "denimShirt": ["denim button-up shirt"],
    "sweatshirt": ["crewneck sweatshirt"],
    "hoodie": ["hoodie", "hooded sweatshirt"],
    "quarterZip": ["quarter-zip pullover", "half-zip sweater with a high collar"],
    "sweater": ["knit sweater", "chunky pullover sweater"],
    "fineKnit": ["thin fine-knit sweater", "merino crew neck"],
    "turtleneck": ["turtleneck sweater"],
    "sweaterVest": ["sleeveless knit sweater vest"],
    "jersey": ["sports team jersey"],
    "workoutTop": ["athletic workout top"],
    "blouse": ["women's blouse"],
    "camisole": ["camisole with thin straps"],
    "cropTop": ["crop top"],
    "bodysuit": ["women's bodysuit top"],
    "tunic": ["long tunic top"],
    "corset": ["corset top"],
    "offShoulder": ["off-the-shoulder top"],
    "sportsBra": ["sports bra"],
    "cardigan": ["cardigan sweater with buttons"],
    "overshirt": ["overshirt", "shirt jacket"],
    "blazer": ["blazer", "sport coat"],
    "denimJacket": ["denim jacket"],
    "leatherJacket": ["leather jacket"],
    "bomber": ["bomber jacket"],
    "trackJacket": ["zip-up track jacket"],
    "fleece": ["fleece jacket"],
    "zipHoodie": ["zip-up hoodie"],
    "windbreaker": ["thin windbreaker jacket"],
    "rainJacket": ["waterproof rain jacket"],
    "puffer": ["quilted puffer jacket"],
    "parka": ["parka with a hood"],
    "coat": ["long wool overcoat", "winter coat"],
    "trenchCoat": ["belted trench coat"],
    "peacoat": ["double-breasted peacoat"],
    "vest": ["sleeveless vest", "puffer vest"],
    "cape": ["cape", "poncho"],
    "shawl": ["shawl", "wrap for the shoulders"],
    "kimono": ["open kimono jacket"],
    "bolero": ["cropped bolero jacket"],
    "jeans": ["pair of jeans", "denim pants"],
    "chinos": ["pair of chinos", "cotton casual pants"],
    "trousers": ["pair of dress pants", "formal trousers"],
    "cargoPants": ["pair of cargo pants with side pockets"],
    "corduroys": ["pair of corduroy pants"],
    "linenPants": ["pair of loose linen pants"],
    "golfPants": ["pair of golf pants"],
    "joggers": ["pair of joggers with cuffed ankles"],
    "sweatpants": ["pair of sweatpants"],
    "trackPants": ["pair of track pants with side stripes"],
    "wideLeg": ["pair of wide-leg pants"],
    "leggings": ["pair of leggings"],
    "capris": ["pair of capri pants"],
    "shorts": ["pair of shorts", "chino shorts"],
    "denimShorts": ["pair of denim shorts"],
    "gymShorts": ["pair of athletic gym shorts"],
    "bikeShorts": ["pair of tight bike shorts"],
    "skirt": ["skirt", "knee-length skirt"],
    "miniSkirt": ["mini skirt"],
    "midiSkirt": ["midi skirt"],
    "maxiSkirt": ["long maxi skirt"],
    "skort": ["skort", "tennis skirt"],
    "dress": ["dress"],
    "sundress": ["light summer sundress"],
    "shirtDress": ["button-up shirt dress"],
    "sweaterDress": ["knit sweater dress"],
    "cocktailDress": ["short cocktail dress"],
    "maxiDress": ["long maxi dress"],
    "gown": ["formal evening gown"],
    "jumpsuit": ["jumpsuit"],
    "romper": ["romper with shorts"],
    "overalls": ["pair of denim overalls"],
    "suit": ["matching two-piece suit"],
    "suitJacket": ["suit jacket"],
    "suitVest": ["formal waistcoat"],
    "tuxedo": ["tuxedo with satin lapels"],
    "pantsuit": ["women's pantsuit"],
    "sneakers": ["pair of sneakers", "casual shoes"],
    "highTops": ["pair of high-top sneakers"],
    "runningShoes": ["pair of running shoes", "athletic sports shoes"],
    "golfShoes": ["pair of golf shoes"],
    "cleats": ["pair of cleats with studs"],
    "dressShoes": ["pair of leather dress shoes", "oxford or derby shoes"],
    "loafers": ["pair of loafers"],
    "boatShoes": ["pair of boat shoes"],
    "slipOns": ["pair of slip-on canvas shoes"],
    "boots": ["pair of boots"],
    "chelseaBoots": ["pair of chelsea boots"],
    "hikingBoots": ["pair of hiking boots"],
    "ankleBoots": ["pair of women's heeled ankle boots"],
    "kneeBoots": ["pair of knee-high boots"],
    "cowboyBoots": ["pair of cowboy boots"],
    "rainBoots": ["pair of rubber rain boots"],
    "sandals": ["pair of sandals with straps"],
    "slides": ["pair of slide sandals"],
    "flipFlops": ["pair of flip flops"],
    "flats": ["pair of ballet flats"],
    "heels": ["pair of high heels", "pair of high-heeled pumps", "pair of strappy stiletto heels"],
    "wedges": ["pair of wedge heels"],
    "clogs": ["pair of clogs"],
    "espadrilles": ["pair of espadrilles"],
    "slippers": ["pair of house slippers"],
    "bag": ["bag"],
    "handbag": ["women's handbag"],
    "tote": ["tote bag"],
    "crossbody": ["crossbody bag with a long strap"],
    "clutch": ["clutch purse"],
    "backpack": ["backpack"],
    "briefcase": ["briefcase", "laptop bag"],
    "messengerBag": ["messenger bag"],
    "duffel": ["duffel bag"],
    "beltBag": ["belt bag", "fanny pack"],
    "wallet": ["wallet"],
    "jewelry": ["piece of jewelry"],
    "necklace": ["necklace"],
    "chain": ["metal neck chain"],
    "bracelet": ["bracelet", "bangle"],
    "ring": ["finger ring"],
    "earrings": ["pair of earrings"],
    "watch": ["wrist watch"],
    "brooch": ["brooch", "lapel pin"],
    "cufflinks": ["pair of cufflinks"],
    "tieClip": ["metal tie clip"],
    "belt": ["belt"],
    "tie": ["necktie"],
    "bowTie": ["bow tie"],
    "pocketSquare": ["folded pocket square"],
    "suspenders": ["pair of suspenders"],
    "hat": ["hat with a brim"],
    "cap": ["baseball cap"],
    "beanie": ["knit beanie"],
    "bucketHat": ["bucket hat"],
    "sunHat": ["wide-brimmed straw sun hat"],
    "fedora": ["fedora hat"],
    "visor": ["sun visor cap"],
    "sunglasses": ["pair of sunglasses"],
    "eyeglasses": ["pair of eyeglasses with clear lenses"],
    "scarf": ["scarf"],
    "bandana": ["bandana", "silk neckerchief"],
    "gloves": ["pair of gloves"],
    "golfGlove": ["single golf glove"],
    "headband": ["headband"],
    "hairAccessory": ["hair clip", "scrunchie"],
    "tights": ["pair of tights"],
    "umbrella": ["umbrella"],
    "swimTrunks": ["pair of swim trunks"],
    "swimsuit": ["one-piece swimsuit"],
    "bikini": ["bikini"],
    "rashGuard": ["swim rash guard"],
    "coverUp": ["sheer beach cover-up"],
    "pajamas": ["pajama set"],
    "nightgown": ["nightgown"],
    "robe": ["bathrobe"],
    "loungewear": ["matching lounge set"],
    "kurta": ["kurta"],
    "sari": ["sari"],
    "lehenga": ["lehenga skirt set"],
    "salwar": ["salwar kameez"],
    "sherwani": ["sherwani"],
    "abaya": ["abaya"],
    "thobe": ["thobe"],
    "hijab": ["hijab headscarf"],
    "kimonoRobe": ["traditional japanese kimono with an obi"],
    "hanbok": ["korean hanbok"],
    "cheongsam": ["chinese cheongsam qipao dress"],
    "aoDai": ["vietnamese ao dai"],
    "dashiki": ["african print dashiki"],
    "kilt": ["scottish tartan kilt"],
    "guayabera": ["guayabera shirt"],
}
# Labels in the test photos, and which of our types count as right.
LABELS = {
    "Tshirts": "tee vNeck graphicTee longSleeve henley polo jersey workoutTop",
    "Shirts": "shirt shortSleeveShirt flannel denimShirt overshirt",
    "Casual Shoes": "sneakers highTops slipOns loafers boatShoes",
    "Sports Shoes": "runningShoes sneakers golfShoes hikingBoots highTops",
    "Formal Shoes": "dressShoes loafers",
    "Sweaters": "sweater fineKnit quarterZip turtleneck cardigan",
    "Sweatshirts": "sweatshirt hoodie zipHoodie quarterZip trackJacket sweater",
    "Jackets": "bomber denimJacket overshirt coat leatherJacket trackJacket fleece windbreaker rainJacket puffer parka zipHoodie vest",
    "Blazers": "blazer suitJacket",
    "Jeans": "jeans",
    "Trousers": "trousers chinos linenPants cargoPants corduroys wideLeg golfPants suitPants",
    "Track Pants": "trackPants joggers sweatpants",
    "Shorts": "shorts gymShorts denimShorts",
    "Skirts": "skirt miniSkirt midiSkirt maxiSkirt",
    "Dresses": "dress sundress shirtDress sweaterDress cocktailDress maxiDress gown",
    "Tops": "blouse camisole tankTop cropTop tunic offShoulder tee",
    "Leggings": "leggings",
    "Capris": "capris",
    "Tunics": "tunic blouse",
    "Jumpsuit": "jumpsuit romper",
    "Handbags": "handbag tote crossbody bag clutch",
    "Clutches": "clutch wallet handbag",
    "Backpacks": "backpack",
    "Wallets": "wallet clutch",
    "Laptop Bag": "briefcase messengerBag",
    "Duffel Bag": "duffel",
    "Heels": "heels wedges sandals",
    "Flats": "flats loafers",
    "Sandals": "sandals slides",
    "Flip Flops": "flipFlops slides sandals",
    "Watches": "watch",
    "Sunglasses": "sunglasses",
    "Belts": "belt",
    "Ties": "tie",
    "Caps": "cap",
    "Scarves": "scarf shawl",
    "Gloves": "gloves",
    "Cufflinks": "cufflinks",
    "Necklace and Chains": "necklace chain",
    "Earrings": "earrings",
    "Ring": "ring",
    "Bracelet": "bracelet",
    "Bangle": "bracelet",
    "Kurtas": "kurta",
    "Kurtis": "kurta tunic",
    "Sarees": "sari",
    "Night suits": "pajamas loungewear",
    "Nightdress": "nightgown",
    "Swimwear": "swimsuit bikini swimTrunks",
    "Lounge Pants": "sweatpants joggers trackPants linenPants pajamas loungewear",
}


class ImageHalf(torch.nn.Module):
    """Takes RGB from 0 to 1, returns a fingerprint of length 1."""
    def __init__(self, encode, mean, std):
        super().__init__()
        self.encode = encode
        self.register_buffer("mean", torch.tensor(mean).view(1, 3, 1, 1))
        self.register_buffer("std", torch.tensor(std).view(1, 3, 1, 1))

    def forward(self, image):
        return torch.nn.functional.normalize(self.encode((image - self.mean) / self.std), dim=-1)


class ClipImage(torch.nn.Module):
    def __init__(self, clip):
        super().__init__()
        self.vision, self.projection = clip.vision_model, clip.visual_projection

    def forward(self, pixels):
        return self.projection(self.vision(pixel_values=pixels, return_dict=False)[1])


def load(name):
    if name == "fashion-clip":
        from transformers import CLIPModel, CLIPTokenizerFast
        clip = CLIPModel.from_pretrained(MODELS[name], attn_implementation="eager").eval()
        tokens = CLIPTokenizerFast.from_pretrained(MODELS[name])
        text = lambda lines: clip.get_text_features(**tokens(lines, padding=True, return_tensors="pt"))
        image = ImageHalf(ClipImage(clip), [0.48145466, 0.4578275, 0.40821073], [0.26862954, 0.26130258, 0.27577711])
    else:
        import open_clip
        path = "hf-hub:" + MODELS[name]
        clip = open_clip.create_model(path).eval()
        tokens = open_clip.get_tokenizer(path)
        text = lambda lines: clip.encode_text(tokens(lines))
        image = ImageHalf(clip.visual, [0.5] * 3, [0.5] * 3)
    return image.eval(), text


def check_types():
    """Stops if this list and the app's types have drifted apart."""
    import re
    swift = (pathlib.Path(__file__).parents[2] / "Kit/Sources/WardrobeKit/ClothingType.swift").read_text()
    known = set(re.findall(r'case \.(\w+): "', swift.split("public enum ClothingType")[1]))
    if set(WORDS) - known:
        sys.exit(f"Not in the app: {sorted(set(WORDS) - known)}")


def uncommon():
    import re
    swift = (pathlib.Path(__file__).parents[2] / "Kit/Sources/WardrobeKit/ClothingType.swift").read_text()
    return set(re.findall(r"\.(\w+)", swift.split("var isUncommon")[1].split(": true")[0]))


def descriptions(text):
    found = {}
    for key, words in WORDS.items():
        lines = [form.format(word) for word in words for form in ("a photo of a {}", "a product photo of a {} on a plain background")]
        vectors = torch.nn.functional.normalize(text(lines), dim=-1)
        found[key] = torch.nn.functional.normalize(vectors.mean(0), dim=-1)
    return found


def square(picture, size=224):
    """The whole piece, centered on white, the way the app draws it."""
    import numpy as np
    from PIL import Image
    picture = picture.convert("RGB")
    picture.thumbnail((size, size), Image.BICUBIC) if max(picture.size) > size else None
    scale = size / max(picture.size)
    picture = picture.resize((max(1, round(picture.width * scale)), max(1, round(picture.height * scale))), Image.BICUBIC)
    page = Image.new("RGB", (size, size), "white")
    page.paste(picture, ((size - picture.width) // 2, (size - picture.height) // 2))
    return torch.from_numpy(np.asarray(page).copy()).permute(2, 0, 1).float() / 255


def score(name, each=40):
    from datasets import load_dataset
    from huggingface_hub import HfApi
    print("LICENSE", name, HfApi().model_info(MODELS[name]).card_data.get("license"))
    image, text = load(name)
    print("IMAGE HALF", round(sum(p.numel() for p in image.parameters()) / 1e6, 1), "million numbers")
    words = descriptions(text)
    keys, table = list(words), torch.stack(list(words.values()))
    photos = load_dataset("ashraq/fashion-product-images-small", split="train")
    picked = collections.defaultdict(list)
    for index, label in enumerate(photos["articleType"]):
        if label in LABELS and len(picked[label]) < each:
            picked[label].append(index)
    first = third = total = 0
    seen, names = [], []
    rare = uncommon()
    handicap = torch.tensor([math.log(0.3) / 100 if key in rare else 0.0 for key in keys])  # the same as in Recognition.swift
    for label, indexes in picked.items():
        vectors = image(torch.stack([square(photos[i]["image"]) for i in indexes]))
        seen, names = seen + [vectors], names + [label] * len(indexes)
        ranks = (vectors @ table.T + handicap).argsort(descending=True)[:, :3].tolist()
        right = set(LABELS[label].split())
        one, three = sum(keys[r[0]] in right for r in ranks), sum(any(keys[k] in right for k in r) for r in ranks)
        wrong = collections.Counter(keys[r[0]] for r in ranks if keys[r[0]] not in right).most_common(2)
        print(f"{label:22} first {one}/{len(ranks)}  top three {three}/{len(ranks)}  mistakes {wrong}")
        first, third, total = first + one, third + three, total + len(ranks)
    alike = torch.cat(seen) @ torch.cat(seen).T
    same = torch.tensor([[a == b for b in names] for a in names])
    upper = torch.triu(torch.ones_like(same), 1).bool()
    for closeness in (0.75, 0.8, 0.85, 0.9, 0.95):
        close = (alike >= closeness) & upper
        print(f"CLOSE {closeness}: {close.sum().item()} pairs, {(close & same).sum().item() / max(1, close.sum().item()):.1%} the same kind, "
              f"covers {(close & same).sum().item() / (same & upper).sum().item():.1%} of same-kind pairs")
    print(f"SCORE {name}: first guess {first / total:.1%}, top three {third / total:.1%}, {total} photos")


def convert(name, folder):
    import coremltools as ct
    import coremltools.optimize.coreml as opt
    folder = pathlib.Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    image, text = load(name)
    traced = torch.jit.trace(image, torch.rand(1, 3, 224, 224))
    model = ct.convert(traced, inputs=[ct.ImageType(name="image", shape=(1, 3, 224, 224), scale=1 / 255, color_layout=ct.colorlayout.RGB)],
                       outputs=[ct.TensorType(name="fingerprint")], minimum_deployment_target=ct.target.iOS18, compute_precision=ct.precision.FLOAT16)
    model = opt.linear_quantize_weights(model, opt.OptimizationConfig(global_config=opt.OpLinearQuantizerConfig(mode="linear_symmetric", weight_threshold=512)))
    model.save(str(folder / "FashionImage.mlpackage"))
    (folder / "FashionWords.json").write_text(json.dumps({key: [round(v, 5) for v in vector.tolist()] for key, vector in descriptions(text).items()}))
    size = sum(f.stat().st_size for f in folder.rglob("*") if f.is_file()) / 1e6
    print(f"SIZE {size:.1f} MB")
    if size > 100:
        sys.exit("Too large to ship")


if __name__ == "__main__":
    check_types()
    torch.manual_seed(0)
    with torch.no_grad():
        score(sys.argv[2]) if sys.argv[1] == "score" else convert(sys.argv[2], sys.argv[3])
