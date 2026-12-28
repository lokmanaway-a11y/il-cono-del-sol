extends RefCounted

# IMA ADPCM mono, indépendant par datagramme pour tolérer les pertes.
const RATE := 16000
const FRAME := 640
const SIZE := 326
const MAGIC := 0xd1
const INITIAL_INDEX := 36
const INDEX_ADJUST := [-1, -1, -1, -1, 2, 4, 6, 8]
const STEPS := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25,
	28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118,
	130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408,
	449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411,
	1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428,
	4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635,
	13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]

static func valid(data: PackedByteArray) -> bool:
	return data.size() == SIZE and data[0] == MAGIC and data[5] < STEPS.size()

static func encode(samples: PackedByteArray, sequence: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(SIZE)
	var predictor := samples.decode_s16(0)
	var index := INITIAL_INDEX
	data[0] = MAGIC
	data.encode_u16(1, sequence)
	data.encode_s16(3, predictor)
	data[5] = index
	for i in range(1, FRAME):
		var step: int = STEPS[index]
		var difference := samples.decode_s16(i * 2) - predictor
		var code := 8 if difference < 0 else 0
		difference = absi(difference)
		if difference >= step:
			code |= 4
			difference -= step
		if difference >= (step >> 1):
			code |= 2
			difference -= step >> 1
		if difference >= (step >> 2):
			code |= 1
		predictor = _predict(predictor, step, code)
		index = clampi(index + INDEX_ADJUST[code & 7], 0, STEPS.size() - 1)
		var offset := 6 + ((i - 1) >> 1)
		data[offset] |= code << (4 * ((i - 1) & 1))
	return data

static func decode(data: PackedByteArray) -> PackedVector2Array:
	var output := PackedVector2Array()
	output.resize(FRAME)
	var predictor := data.decode_s16(3)
	var index := int(data[5])
	output[0] = Vector2.ONE * (predictor / 32768.0)
	for i in range(1, FRAME):
		var offset := 6 + ((i - 1) >> 1)
		var code := (data[offset] >> (4 * ((i - 1) & 1))) & 15
		predictor = _predict(predictor, STEPS[index], code)
		index = clampi(index + INDEX_ADJUST[code & 7], 0, STEPS.size() - 1)
		output[i] = Vector2.ONE * (predictor / 32768.0)
	return output

static func _predict(previous: int, step: int, code: int) -> int:
	var change := step >> 3
	if code & 4:
		change += step
	if code & 2:
		change += step >> 1
	if code & 1:
		change += step >> 2
	if code & 8:
		change = -change
	return clampi(previous + change, -32768, 32767)
