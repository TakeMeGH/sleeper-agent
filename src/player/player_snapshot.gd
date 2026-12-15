class_name PlayerSnapshot
extends RefCounted
## One sample of a player's state on the wire (story 047). A fixed 32-byte packet, little-endian:
##   0 u8 magic 0x50 | 1 u8 version | 2 u32 origin peer id | 6 u32 sender physics clock (1/10000 s, wraps) |
##   10 3 x f32 position |
##   22 u16 yaw | 24 s16 look pitch | 26 u8 flags (bit 0 walking, 1 diving, 2 reloading, 3 on floor; bits 4-6 the
##   dive phase) | 27 u8 consuming (consume_kinds index + 1) | 28 u8 gun (gun_ids index + 1) | 29 u8 shot counter
##   (wraps) | 30 u8 placement counter (wraps; changes when the game places the player: a level load) | 31 u8 hit
##   counter (wraps; story 049, version 2: one step per hit the player took, so teammates draw a flinch).
## A receiver drops a packet with another magic, version or size (logged), so a newer format never reads as garbage.
## The host overwrites the origin with the real sender before forwarding: a client cannot speak for another player.

const MAGIC: int = 0x50
const VERSION: int = 2
const SIZE: int = 32
const OFFSET_ORIGIN: int = 2
const FLAG_WALKING: int = 1
const FLAG_DIVING: int = 2
const FLAG_RELOADING: int = 4
const FLAG_ON_FLOOR: int = 8
const PHASE_SHIFT: int = 4
const PHASE_MASK: int = 7
## Positions further out than this (metres) are refused as garbage.
const MAX_COORDINATE: float = 100000.0
## Units of time_stamp per second.
const TIME_UNITS_PER_SECOND: int = 10000
## Half the range of the 8-bit shot counter (it wraps at 256): a receiver counts a forward step below this as new
## shots, and a step at or above it as an old or reordered snapshot (no shots).
const SHOT_COUNTER_HALF_RANGE: int = 128

## Peer id of the player this is about.
var origin_peer: int = 0
## The sender's physics clock when sampled (its physics tick / tick rate), in 1/TIME_UNITS_PER_SECOND s; wraps at 2^32.
## The physics clock, not the wall clock: the position is that tick's result, and a tick run late in a burst would
## otherwise carry a late stamp and pull the receiver's clock ahead of the data (measured: 84 of 358 frames starved).
var time_stamp: int = 0
## Receiver side only: the sender's clock in seconds since that sender's first snapshot (set by RemotePlayer).
var time_sec: float = 0.0
var position: Vector3 = Vector3.ZERO
## Body yaw, radians (the player's global rotation y).
var yaw: float = 0.0
## Look pitch, radians (the head's rotation x; negative looks down).
var pitch: float = 0.0
var walking: bool = false
var diving: bool = false
## DiveState.Phase as an int (0 = IDLE).
var dive_phase: int = 0
var reloading: bool = false
var on_floor: bool = true
## PlayerSyncData.consume_kinds index + 1; 0 = not consuming.
var consume_index: int = 0
## PlayerSyncData.gun_ids index + 1; 0 = unknown.
var gun_index: int = 0
var shot_counter: int = 0
var place_counter: int = 0
## Hits this player took (wraps at 256; a forward step below SHOT_COUNTER_HALF_RANGE is new hits).
var hit_counter: int = 0


## The packet for this snapshot.
func encode() -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(SIZE)
	bytes.encode_u8(0, MAGIC)
	bytes.encode_u8(1, VERSION)
	bytes.encode_u32(OFFSET_ORIGIN, origin_peer)
	bytes.encode_u32(6, time_stamp & 0xFFFFFFFF)
	bytes.encode_float(10, position.x)
	bytes.encode_float(14, position.y)
	bytes.encode_float(18, position.z)
	bytes.encode_u16(22, quantize_yaw(yaw))
	bytes.encode_s16(24, quantize_pitch(pitch))
	var flags: int = (dive_phase & PHASE_MASK) << PHASE_SHIFT
	if walking:
		flags |= FLAG_WALKING
	if diving:
		flags |= FLAG_DIVING
	if reloading:
		flags |= FLAG_RELOADING
	if on_floor:
		flags |= FLAG_ON_FLOOR
	bytes.encode_u8(26, flags)
	bytes.encode_u8(27, clampi(consume_index, 0, 255))
	bytes.encode_u8(28, clampi(gun_index, 0, 255))
	bytes.encode_u8(29, shot_counter & 0xFF)
	bytes.encode_u8(30, place_counter & 0xFF)
	bytes.encode_u8(31, hit_counter & 0xFF)
	return bytes


## The snapshot in [param bytes], or null when it is not a version-1 player packet of the right size and sane values.
static func decode(bytes: PackedByteArray) -> PlayerSnapshot:
	if bytes.size() != SIZE or bytes.decode_u8(0) != MAGIC or bytes.decode_u8(1) != VERSION:
		return null
	var s: PlayerSnapshot = PlayerSnapshot.new()
	s.origin_peer = bytes.decode_u32(OFFSET_ORIGIN)
	s.time_stamp = bytes.decode_u32(6)
	s.position = Vector3(bytes.decode_float(10), bytes.decode_float(14), bytes.decode_float(18))
	if not s.position.is_finite() or absf(s.position.x) > MAX_COORDINATE or absf(s.position.y) > MAX_COORDINATE \
			or absf(s.position.z) > MAX_COORDINATE:
		return null
	s.yaw = dequantize_yaw(bytes.decode_u16(22))
	s.pitch = dequantize_pitch(bytes.decode_s16(24))
	var flags: int = bytes.decode_u8(26)
	s.walking = flags & FLAG_WALKING != 0
	s.diving = flags & FLAG_DIVING != 0
	s.reloading = flags & FLAG_RELOADING != 0
	s.on_floor = flags & FLAG_ON_FLOOR != 0
	s.dive_phase = (flags >> PHASE_SHIFT) & PHASE_MASK
	s.consume_index = bytes.decode_u8(27)
	s.gun_index = bytes.decode_u8(28)
	s.shot_counter = bytes.decode_u8(29)
	s.place_counter = bytes.decode_u8(30)
	s.hit_counter = bytes.decode_u8(31)
	return s


## True when [param bytes] starts like a player packet (any version): the stream's raw packets, not someone else's.
static func is_player_packet(bytes: PackedByteArray) -> bool:
	return bytes.size() >= 2 and bytes.decode_u8(0) == MAGIC


## Writes [param peer_id] as the origin of an encoded packet (the host, before forwarding).
static func set_origin(bytes: PackedByteArray, peer_id: int) -> void:
	bytes.encode_u32(OFFSET_ORIGIN, peer_id)


## Yaw (radians) to 16 bits over a full turn (0.0055 degrees a step).
static func quantize_yaw(angle: float) -> int:
	return clampi(roundi((wrapf(angle, -PI, PI) + PI) / TAU * 65535.0), 0, 65535)


static func dequantize_yaw(value: int) -> float:
	return float(value) / 65535.0 * TAU - PI


## Pitch (radians, -90..90 degrees) to a signed 16-bit value.
static func quantize_pitch(angle: float) -> int:
	return clampi(roundi(angle / (PI * 0.5) * 32767.0), -32767, 32767)


static func dequantize_pitch(value: int) -> float:
	return float(value) / 32767.0 * PI * 0.5
