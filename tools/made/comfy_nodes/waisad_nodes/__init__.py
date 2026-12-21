"""WAISAD's own ComfyUI nodes (the plan's "Whole from every side"): copied into ComfyUI/custom_nodes/waisad_nodes.

Trellis2Stage: ComfyUI's TRELLIS.2 is one model of four 1.2 GB parts (the structure, the shape at
512 and at 1024, the colours), and the whole of it goes onto the card for every sampling step,
though each step only ever runs one part. This hands a step a model holding just its part (the
others left out, sharing the same weights, so nothing more in memory): 1.2 GB on the card at a
time, not 5, so TRELLIS.2 fits beside the game and its storyteller.
"""
import copy

import comfy.model_management

PARTS = {"structure": "structure_model", "shape_512": "img2shape_512", "shape": "img2shape", "colours": "shape2txt"}


def only_part(model, stage: str):
    base = copy.copy(model.model)
    base._modules = dict(base._modules)  # its own list of parts; the parts themselves shared
    net = copy.copy(base.diffusion_model)
    net._modules = dict(net._modules)
    for name in PARTS.values():
        if name != PARTS[stage] and name in net._modules:
            net._modules[name] = None
    base._modules["diffusion_model"] = net
    kept = model.clone(model_override=(base, model.get_clone_model_override()[1]))
    kept.size = comfy.model_management.module_size(base)
    return kept


class Trellis2Stage:
    @classmethod
    def INPUT_TYPES(cls):  # noqa: N802 (ComfyUI's name)
        return {"required": {"model": ("MODEL",), "stage": (list(PARTS),)}}

    RETURN_TYPES = ("MODEL",)
    FUNCTION = "run"
    CATEGORY = "waisad"

    def run(self, model, stage):
        return (only_part(model, stage),)


NODE_CLASS_MAPPINGS = {"WaisadTrellis2Stage": Trellis2Stage}
NODE_DISPLAY_NAME_MAPPINGS = {"WaisadTrellis2Stage": "TRELLIS.2: one stage's part only (WAISAD)"}
