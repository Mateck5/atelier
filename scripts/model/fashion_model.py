"""Scores fashion recognition models on product photos, or converts one for iPhone.

  fashion_model.py score   <model>
  fashion_model.py convert <model> <output folder>
"""
import collections, json, pathlib, sys
import torch

MODELS = {"fashion-clip": "patrickjohncyh/fashion-clip", "fashion-siglip": "Marqo/marqo-fashionSigLIP"}
# Keys match ClothingType in the app.
WORDS = {
    "tee": ["short-sleeve t-shirt", "crew neck tee"], "longSleeve": ["long-sleeve t-shirt"], "polo": ["polo shirt with a collar and short sleeves"],
    "quarterZip": ["quarter-zip pullover", "half-zip sweater with a high collar"], "shirt": ["button-up shirt with a collar", "dress shirt"],
    "sweater": ["knit sweater", "chunky pullover sweater"], "fineKnit": ["thin fine-knit sweater", "merino crew neck"],
    "workoutTop": ["athletic workout top", "sports tank top"], "overshirt": ["overshirt", "shirt jacket"], "denimJacket": ["denim jacket"],
    "bomber": ["bomber jacket"], "blazer": ["blazer", "suit jacket"], "coat": ["long coat", "winter coat"], "hoodie": ["hoodie", "hooded sweatshirt"], "vest": ["sleeveless vest", "puffer vest"],
    "jeans": ["pair of jeans", "denim pants"], "chinos": ["pair of chinos", "cotton casual pants"], "trousers": ["pair of dress pants", "formal trousers"],
    "shorts": ["pair of shorts"], "skirt": ["skirt"], "dress": ["dress"], "sneakers": ["pair of sneakers", "casual shoes"], "boots": ["pair of boots"],
    "dressShoes": ["pair of leather dress shoes", "oxford or derby shoes"], "runningShoes": ["pair of running shoes", "athletic sports shoes"],
    "golfShoes": ["pair of golf shoes"],
    "sandals": ["pair of sandals", "flip flops"], "heels": ["pair of high heels"], "bag": ["handbag", "backpack"], "hat": ["hat", "baseball cap"],
    "jewelry": ["necklace", "bracelet", "ring", "pair of earrings"], "belt": ["belt"], "tie": ["necktie"], "watch": ["wrist watch"],
    "sunglasses": ["pair of sunglasses"], "scarf": ["scarf"],
}
# Labels in the test photos, and which of our types count as right.
LABELS = {
    "Tshirts": "tee polo longSleeve", "Shirts": "shirt overshirt", "Casual Shoes": "sneakers", "Sports Shoes": "runningShoes sneakers", "Formal Shoes": "dressShoes",
    "Sweaters": "sweater fineKnit quarterZip", "Sweatshirts": "hoodie sweater quarterZip", "Jackets": "bomber denimJacket overshirt coat", "Jeans": "jeans",
    "Trousers": "trousers chinos", "Shorts": "shorts", "Skirts": "skirt", "Dresses": "dress", "Handbags": "bag", "Backpacks": "bag", "Heels": "heels",
    "Sandals": "sandals", "Flip Flops": "sandals", "Watches": "watch", "Sunglasses": "sunglasses", "Belts": "belt", "Ties": "tie", "Caps": "hat",
    "Scarves": "scarf", "Necklace and Chains": "jewelry", "Earrings": "jewelry",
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
    for label, indexes in picked.items():
        vectors = image(torch.stack([square(photos[i]["image"]) for i in indexes]))
        seen, names = seen + [vectors], names + [label] * len(indexes)
        ranks = (vectors @ table.T).argsort(descending=True)[:, :3].tolist()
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
    torch.manual_seed(0)
    with torch.no_grad():
        score(sys.argv[2]) if sys.argv[1] == "score" else convert(sys.argv[2], sys.argv[3])
