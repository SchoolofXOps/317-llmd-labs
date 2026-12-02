#!/usr/bin/env python3
"""KV-cache memory arithmetic for a transformer model. Standard library only.

bytes per token = 2 (K and V) x layers x kv_heads x head_dim x dtype_bytes
Take layers, kv_heads and head_dim from the model's config.json
(num_hidden_layers, num_key_value_heads, head_dim or hidden_size / num_attention_heads).
"""
import argparse

ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument("--name", default="model")
ap.add_argument("--layers", type=int, required=True)
ap.add_argument("--kv-heads", type=int, required=True)
ap.add_argument("--head-dim", type=int, required=True)
ap.add_argument("--dtype-bytes", type=int, default=2, help="2 for fp16/bf16, 1 for fp8")
ap.add_argument("--tokens", type=int, default=4096, help="prompt + output tokens per sequence")
ap.add_argument("--gpu-gib", type=float, default=80, help="GPU memory")
ap.add_argument("--weights-gib", type=float, required=True, help="model weights in GiB")
ap.add_argument("--utilisation", type=float, default=0.9, help="fraction of GPU memory the server may use")
a = ap.parse_args()

per_token = 2 * a.layers * a.kv_heads * a.head_dim * a.dtype_bytes
per_seq_gib = per_token * a.tokens / 2**30
free_gib = a.gpu_gib * a.utilisation - a.weights_gib
print(f"{a.name}")
print(f"  KV bytes per token      : {per_token} bytes ({per_token / 1024:.0f} KiB)")
print(f"  KV per {a.tokens}-token sequence: {per_seq_gib:.2f} GiB")
print(f"  free for KV cache       : {free_gib:.1f} GiB of {a.gpu_gib:.0f} GiB GPU at {a.utilisation:.0%} usable")
print(f"  sequences that fit      : {int(free_gib / per_seq_gib)}")
print(f"  tokens that fit         : {int(free_gib * 2**30 / per_token)}")
