extends RefCounted
## Small helpers for embedding vectors.


## Cosine similarity: 1 for the same direction, 0 for unrelated; 0 if either is empty or zero.
static func cosine(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	if a.is_empty() or a.size() != b.size():
		return 0.0
	var dot := 0.0
	var aa := 0.0
	var bb := 0.0
	for i in a.size():
		dot += a[i] * b[i]
		aa += a[i] * a[i]
		bb += b[i] * b[i]
	if aa == 0.0 or bb == 0.0:
		return 0.0
	return dot / sqrt(aa * bb)


## The index of the candidate closest to the query (-1 if there are none).
static func nearest(query: PackedFloat32Array, candidates: Array) -> int:
	var best := -1
	var best_score := -INF
	for i in candidates.size():
		var score := cosine(query, candidates[i])
		if score > best_score:
			best_score = score
			best = i
	return best
