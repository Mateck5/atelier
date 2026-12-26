# Other people's work in Atelier

Atelier itself is under the GPL-3.0, in [LICENSE](LICENSE).

## Marqo-FashionSigLIP

Recognizes what a piece of clothing is. It's made by Marqo and used under the [Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0).

- Source: https://huggingface.co/Marqo/marqo-fashionSigLIP
- Changes: only the image half is included, converted to Core ML with its weights stored in 8 bits. The clothing descriptions are worked out ahead of time and stored as numbers.
- How it's made: `scripts/model/fashion_model.py`
