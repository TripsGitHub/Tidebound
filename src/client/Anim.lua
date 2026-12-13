-- Code-driven character animation: no uploaded animation assets needed.
--
-- Every client animates every R15 character by setting each joint's Transform every
-- frame, just before physics runs. That works for both kinds of R15 joint: classic
-- Motor6Ds and the AnimationConstraints that Roblox's Avatar Joint Upgrade swaps in
-- (their C0/C1 are read-only, so writing C0 silently did nothing on new avatars).
-- Idle, jump, swim and climb use Roblox's default animations; running on the ground is
-- our own (runPose). On top
-- of them this module only drives:
--   1. Holding a tool: the right arm hangs relaxed with the tool pointing ahead
--      (Island Tribes style), breathing with the idle and swinging a little as you run.
--   2. One-off actions (Anim.play): chop, slash, eat, place, pick up, drawing and
--      stowing a tool, and putting on each piece of armour.
--
-- Angles are in degrees, as (x, y, z) rotations of each joint:
--   Shoulder/Hip x+ swings the limb forward, Elbow x+ bends the forearm forward,
--   Knee x- bends the shin back, Ankle x- points the toes down,
--   Root/Waist x- leans forward and y twists, Neck x- looks down,
--   RightShoulder z+ / LeftShoulder z- lifts the arm out to the side.
-- RootPos moves the whole body (studs), for bobbing and crouching.
--
-- Keeping it smooth (not stiff or robotic):
--   * Keys are joined by a spline that carries speed through each key (Catmull-Rom),
--     so a swing flows wind-up -> strike -> follow-through. A key marked stop = true
--     pauses there (the hang at the top of a wind-up).
--   * A new action blends in from wherever the arm already is (BLEND_IN), so
--     swinging again mid-swing or swinging right after drawing never snaps.
--   * Joints we let go of ease back into Roblox's own animation (FADE_OUT).
-- The swing poses were solved against tool directions taken from Island Tribes
-- footage and checked in preview renders (docs/previews/anim3).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Items = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Items)
local Anim = {}

type Pose = { [string]: Vector3 }
type Key = { t: number, pose: Pose?, stop: boolean? } -- pose nil = back to whatever the body is doing; stop = pause at this key

local JOINTS: { [string]: { string } } = {
	Root = { "LowerTorso", "Root" },
	Waist = { "UpperTorso", "Waist" },
	Neck = { "Head", "Neck" },
	RightShoulder = { "RightUpperArm", "RightShoulder" },
	RightElbow = { "RightLowerArm", "RightElbow" },
	RightWrist = { "RightHand", "RightWrist" },
	LeftShoulder = { "LeftUpperArm", "LeftShoulder" },
	LeftElbow = { "LeftLowerArm", "LeftElbow" },
	LeftWrist = { "LeftHand", "LeftWrist" },
	RightHip = { "RightUpperLeg", "RightHip" },
	RightKnee = { "RightLowerLeg", "RightKnee" },
	RightAnkle = { "RightFoot", "RightAnkle" },
	LeftHip = { "LeftUpperLeg", "LeftHip" },
	LeftKnee = { "LeftLowerLeg", "LeftKnee" },
	LeftAnkle = { "LeftFoot", "LeftAnkle" },
}

-- In one-off actions, arm joints take the action's angle outright; everything else
-- (torso, legs, RootPos) is added on top of the walk so you can chop while walking.
local ABSOLUTE = {
	RightShoulder = true, RightElbow = true, RightWrist = true,
	LeftShoulder = true, LeftElbow = true, LeftWrist = true,
}

local V = Vector3.new

-- Holding a tool, Island Tribes style: the arm hangs relaxed at your side, a little
-- forward and out, elbow soft, and the tool points out in front of you from the fist
-- (the grip angle per tool is in Appearance.setTool).
local HOLD: Pose = {
	RightShoulder = V(12, 0, 6),
	RightElbow = V(18, 0, 0),
}

-- R15 crossbow poses: both palms move with the stock. The waist counterturn
-- cancels the 46 degree grip yaw, keeping the shot forward. This layer only
-- drives character joints; the camera hands still receive the "shoot" action.
local function brace(rs, re, rw, ls, le, lw): Pose
	return {RightShoulder=rs, RightElbow=re, RightWrist=rw,
		LeftShoulder=ls, LeftElbow=le, LeftWrist=lw}
end
local carry = brace(V(27.5,54,-33.2), V(87.1,2.4,-6.2), V(-25,2,20.3),
	V(42,4.6,57.6), V(12.7,-0.2,-7.3), V(11.4,-8,-31.4))
local sight = brace(V(37.6,53.6,-35.2), V(102.7,1.8,-7.2), V(-33.8,-2.3,19.9),
	V(53.3,-10.5,59.1), V(39.6,-2.6,-1.1), V(3.6,-13.7,-38.6))
local kick = brace(V(26.2,57.3,-27), V(115.2,2.2,-9), V(-33.3,-0.8,20.9),
	V(56.3,-14.3,63.5), V(43,-3.3,-0.4), V(3.4,-16.6,-39.3))
kick.RootPos = V(0,0,0.065)
local resetStock = brace(V(28.8,55.7,-34), V(85.2,2,-6.3), V(-32.2,-2.3,22.2),
	V(39,9.5,60.1), V(5.3,0.9,-14.4), V(9.2,-1.9,-24.2))
local crossbowShot: {Key} = {
	{t=0}, {t=0.085,pose=sight,stop=true}, {t=0.15,pose=kick,stop=true},
	{t=0.25,pose=sight}, {t=0.43,pose=resetStock,stop=true}, {t=0.6},
}

-- Seconds an action takes to blend in from wherever the arm was, and for a joint
-- an action or the hold lets go of to ease back into Roblox's own animation.
local BLEND_IN = 0.08
local FADE_OUT = 0.18

local ANIMS: { [string]: { Key } } = {
	-- Tools (harvesters, the Rock): an overhead chop, Island Tribes style. The arm
	-- whips up so the tool is behind your head, hangs there for a beat, then comes
	-- straight down hard in front of you and settles back to the hold. About 0.5s,
	-- the hit lands at 0.2s.
	swing = {
		{ t = 0 },
		{ t = 0.12, stop = true, pose = { RightShoulder = V(141, 10, -3), RightElbow = V(67, 0, 0), RightWrist = V(3, 0, 0), Waist = V(5, -10, 0), Neck = V(5, 0, 0) } },
		{ t = 0.2, pose = { RightShoulder = V(51, -34, -24), RightElbow = V(0, 0, 0), RightWrist = V(-22, 0, 0), Waist = V(-12, 8, 0), Neck = V(-8, 0, 0) } },
		{ t = 0.3, pose = { RightShoulder = V(26, -36, -29), RightElbow = V(0, 0, 0), RightWrist = V(-20, 0, 0), Waist = V(-7, 5, 0), Neck = V(-4, 0, 0) } },
		{ t = 0.5 },
	},
	-- Weapons (clubs and swords) swing as a two-hit combo (Effects.swing alternates
	-- them). The first is Island Tribes' big chop: up high on your right, then down
	-- and across your body to your left hip. The next comes back the other way, a
	-- backhand from your left shoulder out to your right. The body twists into each.
	slash = {
		{ t = 0 },
		{ t = 0.13, stop = true, pose = { RightShoulder = V(122, -14, 17), RightElbow = V(39, 0, 0), RightWrist = V(-3, 0, 0), Waist = V(4, -25, 0), Neck = V(0, 10, 0) } },
		{ t = 0.22, pose = { RightShoulder = V(85, 40, -18), RightElbow = V(0, 0, 0), RightWrist = V(-23, 0, 0), Waist = V(-10, 15, 0), Neck = V(-4, -5, 0) } },
		{ t = 0.3, pose = { RightShoulder = V(46, 31, -43), RightElbow = V(0, 0, 0), RightWrist = V(-22, 0, 0), Waist = V(-8, 28, 0), Neck = V(-3, -10, 0) } },
		{ t = 0.55 },
	},
	slashBack = {
		{ t = 0 },
		{ t = 0.12, stop = true, pose = { RightShoulder = V(40, 110, 50), RightElbow = V(30, 0, 0), RightWrist = V(0, 0, 0), Waist = V(2, 30, 0), Neck = V(0, -10, 0) } },
		{ t = 0.21, pose = { RightShoulder = V(72, 19, -33), RightElbow = V(0, 0, 0), RightWrist = V(-26, 0, 0), Waist = V(-6, -5, 0), Neck = V(-2, 0, 0) } },
		{ t = 0.29, pose = { RightShoulder = V(66, -10, -1), RightElbow = V(0, 0, 0), RightWrist = V(-22, 0, 0), Waist = V(-4, -25, 0), Neck = V(0, 8, 0) } },
		{ t = 0.55 },
	},
	-- Bow: raise it level, draw the string back to the cheek, loose.
	shoot = {
		{ t = 0 },
		-- The left hand comes up to the string beside the bow, draws it back to the cheek,
		-- and flicks open on the release.
		{ t = 0.12, pose = { RightShoulder = V(90, 0, 0), RightElbow = V(10, 0, 0), LeftShoulder = V(88, 0, 22), LeftElbow = V(24, 0, 0), Waist = V(0, -30, 0), Neck = V(0, 25, 0) } },
		{ t = 0.3, pose = { RightShoulder = V(90, 0, 0), RightElbow = V(18, 0, 0), LeftShoulder = V(84, 0, 34), LeftElbow = V(120, 0, 0), Waist = V(0, -34, 0), Neck = V(0, 28, 0), RootPos = V(0, 0, 0.06) } },
		{ t = 0.36, pose = { RightShoulder = V(96, 0, 0), RightElbow = V(4, 0, 0), LeftShoulder = V(76, 0, 12), LeftElbow = V(70, 0, 0), Waist = V(0, -30, 0), Neck = V(0, 25, 0) } },
		{ t = 0.6 },
	},
	-- Bring food to the mouth and chew twice.
	eat = {
		{ t = 0 },
		{ t = 0.15, pose = { RightShoulder = V(75, 0, -28), RightElbow = V(115, 0, 0), Neck = V(-8, 0, 0) } },
		{ t = 0.3, pose = { RightShoulder = V(68, 0, -28), RightElbow = V(105, 0, 0), Neck = V(-14, 0, 0) } },
		{ t = 0.45, pose = { RightShoulder = V(75, 0, -28), RightElbow = V(115, 0, 0), Neck = V(-6, 0, 0) } },
		{ t = 0.6, pose = { RightShoulder = V(68, 0, -28), RightElbow = V(105, 0, 0), Neck = V(-14, 0, 0) } },
		{ t = 0.85 },
	},
	-- Set a wall or campfire down: reach forward and press it into place.
	place = {
		{ t = 0 },
		{ t = 0.12, pose = { RightShoulder = V(70, 0, 4), RightElbow = V(20, 0, 0), Waist = V(-12, 0, 0), Neck = V(-8, 0, 0) } },
		{ t = 0.22, pose = { RightShoulder = V(40, 0, 4), RightElbow = V(6, 0, 0), Waist = V(-20, 0, 0), Neck = V(-12, 0, 0) } },
		{ t = 0.42 },
	},
	-- Bend down and grab something off the ground (knees bend too, so it reads as a crouch).
	pickup = {
		{ t = 0 },
		{ t = 0.16, pose = { Waist = V(-32, 0, 0), Root = V(-6, 0, 0), RootPos = V(0, -0.35, 0), RightHip = V(28, 0, 0), LeftHip = V(28, 0, 0),
			RightKnee = V(-40, 0, 0), LeftKnee = V(-40, 0, 0), RightShoulder = V(55, 0, 6), RightElbow = V(8, 0, 0), Neck = V(-10, 0, 0) } },
		{ t = 0.26, pose = { Waist = V(-32, 0, 0), Root = V(-6, 0, 0), RootPos = V(0, -0.35, 0), RightHip = V(28, 0, 0), LeftHip = V(28, 0, 0),
			RightKnee = V(-40, 0, 0), LeftKnee = V(-40, 0, 0), RightShoulder = V(48, 0, 6), RightElbow = V(30, 0, 0), Neck = V(-10, 0, 0) } },
		{ t = 0.45 },
	},

	-- Equipping -----------------------------------------------------------------------
	-- Draw a tool: the hand drops to the hip, then swings the tool up into the hold.
	draw = {
		{ t = 0 },
		{ t = 0.1, pose = { RightShoulder = V(-28, 0, 22), RightElbow = V(8, 0, 0), Waist = V(0, -10, 0), Neck = V(-4, -6, 0) } },
		{ t = 0.22, pose = { RightShoulder = V(70, 0, 6), RightElbow = V(50, 0, 0), Waist = V(2, 6, 0) } },
		{ t = 0.3, pose = { RightShoulder = V(22, 0, 6), RightElbow = V(26, 0, 0), Waist = V(0, 2, 0) } },
		{ t = 0.42 },
	},
	-- Put a tool away: tuck it back to the hip.
	stow = {
		{ t = 0 },
		{ t = 0.12, pose = { RightShoulder = V(-30, 0, 20), RightElbow = V(12, 0, 0), Waist = V(0, -8, 0) } },
		{ t = 0.32 },
	},
	-- Helmet: both hands lift it onto the head and press it down.
	dress_head = {
		{ t = 0 },
		{ t = 0.16, pose = { RightShoulder = V(160, 0, -22), RightElbow = V(85, 0, 0), LeftShoulder = V(160, 0, 22), LeftElbow = V(85, 0, 0), Neck = V(6, 0, 0) } },
		{ t = 0.3, pose = { RightShoulder = V(150, 0, -26), RightElbow = V(100, 0, 0), LeftShoulder = V(150, 0, 26), LeftElbow = V(100, 0, 0), Neck = V(-8, 0, 0), RootPos = V(0, -0.08, 0) } },
		{ t = 0.4, pose = { RightShoulder = V(152, 0, -24), RightElbow = V(95, 0, 0), LeftShoulder = V(152, 0, 24), LeftElbow = V(95, 0, 0), Neck = V(-3, 0, 0) } },
		{ t = 0.62 },
	},
	-- Chestplate: grab the edges and tug it down into place, chest out.
	dress_body = {
		{ t = 0 },
		{ t = 0.14, pose = { RightShoulder = V(50, 0, -16), RightElbow = V(95, 0, 0), LeftShoulder = V(50, 0, 16), LeftElbow = V(95, 0, 0), Waist = V(-6, 0, 0), Neck = V(-10, 0, 0) } },
		{ t = 0.3, pose = { RightShoulder = V(18, 0, -10), RightElbow = V(60, 0, 0), LeftShoulder = V(18, 0, 10), LeftElbow = V(60, 0, 0), Waist = V(6, 0, 0), Neck = V(4, 0, 0), RootPos = V(0, 0.06, 0) } },
		{ t = 0.4, pose = { RightShoulder = V(14, 0, 6), RightElbow = V(20, 0, 0), LeftShoulder = V(14, 0, -6), LeftElbow = V(20, 0, 0), Waist = V(4, 0, 0) } },
		{ t = 0.62 },
	},
	-- Leggings: crouch, slap both thighs, stand up.
	dress_legs = {
		{ t = 0 },
		{ t = 0.16, pose = { Waist = V(-26, 0, 0), RootPos = V(0, -0.3, 0), RightHip = V(22, 0, 0), LeftHip = V(22, 0, 0), RightKnee = V(-34, 0, 0), LeftKnee = V(-34, 0, 0),
			RightShoulder = V(40, 0, 4), RightElbow = V(10, 0, 0), LeftShoulder = V(40, 0, -4), LeftElbow = V(10, 0, 0), Neck = V(-10, 0, 0) } },
		{ t = 0.28, pose = { Waist = V(-22, 0, 0), RootPos = V(0, -0.26, 0), RightHip = V(20, 0, 0), LeftHip = V(20, 0, 0), RightKnee = V(-30, 0, 0), LeftKnee = V(-30, 0, 0),
			RightShoulder = V(20, 0, 10), RightElbow = V(6, 0, 0), LeftShoulder = V(20, 0, -10), LeftElbow = V(6, 0, 0), Neck = V(-8, 0, 0) } },
		{ t = 0.66 },
	},
	-- Boots: lift each foot and stamp it down.
	dress_feet = {
		{ t = 0 },
		{ t = 0.14, pose = { RightHip = V(40, 0, 0), RightKnee = V(-60, 0, 0), RightAnkle = V(10, 0, 0), RootPos = V(0, -0.05, 0), Waist = V(-4, 6, 0),
			RightShoulder = V(-6, 0, 14), LeftShoulder = V(10, 0, -14) } },
		{ t = 0.24, pose = { RootPos = V(0, -0.14, 0), RightKnee = V(-10, 0, 0), LeftKnee = V(-10, 0, 0), RightShoulder = V(0, 0, 10), LeftShoulder = V(0, 0, -10) } },
		{ t = 0.38, pose = { LeftHip = V(40, 0, 0), LeftKnee = V(-60, 0, 0), LeftAnkle = V(10, 0, 0), RootPos = V(0, -0.05, 0), Waist = V(-4, -6, 0),
			RightShoulder = V(10, 0, 14), LeftShoulder = V(-6, 0, -14) } },
		{ t = 0.48, pose = { RootPos = V(0, -0.14, 0), RightKnee = V(-10, 0, 0), LeftKnee = V(-10, 0, 0), RightShoulder = V(0, 0, 10), LeftShoulder = V(0, 0, -10) } },
		{ t = 0.66 },
	},
	-- Bag: thumbs hook the straps at the chest, then hitch it up onto the back with a shrug.
	dress_bag = {
		{ t = 0 },
		{ t = 0.14, pose = { RightShoulder = V(28, 0, -12), RightElbow = V(118, 0, 0), LeftShoulder = V(28, 0, 12), LeftElbow = V(118, 0, 0), Waist = V(-8, 0, 0), Neck = V(-6, 0, 0) } },
		{ t = 0.26, pose = { RightShoulder = V(18, 0, -8), RightElbow = V(132, 0, 0), LeftShoulder = V(18, 0, 8), LeftElbow = V(132, 0, 0), Waist = V(6, 0, 0), Neck = V(4, 0, 0), RootPos = V(0, 0.12, 0) } },
		{ t = 0.5 },
	},
}

-- Reactions: added on top of everything, never interrupt an action.
local REACTS: { [string]: { Key } } = {
	land = {
		{ t = 0 },
		{ t = 0.06, pose = { RootPos = V(0, -0.38, 0), RightHip = V(26, 0, 0), LeftHip = V(26, 0, 0), RightKnee = V(-44, 0, 0), LeftKnee = V(-44, 0, 0),
			RightAnkle = V(14, 0, 0), LeftAnkle = V(14, 0, 0), Waist = V(-10, 0, 0), RightShoulder = V(0, 0, 8), LeftShoulder = V(0, 0, -8) } },
		{ t = 0.28 },
	},
	hurt = {
		{ t = 0 },
		{ t = 0.06, pose = { Waist = V(12, 0, 0), Neck = V(14, 0, 0), Root = V(5, 0, 0), RightShoulder = V(-8, 0, 12), LeftShoulder = V(-8, 0, -12) } },
		{ t = 0.3 },
	},
}

local DRESS_ORDER = { "head", "body", "legs", "feet", "bag" }

-- Per character -------------------------------------------------------------------------

type State = {
	phase: number,
	speed: number, -- smoothed horizontal speed
	air: number, -- 0 grounded .. 1 in the air (smoothed)
	airborne: boolean,
	airSince: number,
	fallSpeed: number,
	action: { name: string, start: number, from: Pose?, contact: Vector3?, useId: string? }?,
	react: { name: string, start: number, scale: number }?,
	health: number?,
	held: string?,
	armour: { [string]: string }?,
	armourFolder: Instance?,
	born: number,
	run: number?, -- 0..1 how much of our own run is showing
	last: Pose?, -- the arm/action pose applied last frame
	fade: { [string]: { v: Vector3, w: number } }?, -- joints easing back to Roblox's pose
}

local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any
local baseC0: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

local function stateOf(character: Model): State
	local s = states[character]
	if not s then
		s = { phase = 0, speed = 0, air = 0, airborne = false, airSince = 0, fallSpeed = 0, born = os.clock() }
		states[character] = s
	end
	return s
end

-- A joint is a Motor6D or (with the Avatar Joint Upgrade) an AnimationConstraint.
-- Both have a writable Transform.
local function motorsOf(character: Model): { [string]: any }
	local out = {}
	for joint, path in JOINTS do
		local part = character:FindFirstChild(path[1])
		local m = part and part:FindFirstChild(path[2])
		if m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint")) then
			out[joint] = m
		end
	end
	return out
end

local function smooth(a: number): number
	return a * a * (3 - 2 * a)
end

local function get(p: Pose, k: string): Vector3
	return p[k] or Vector3.zero
end

local function mix(a: Pose, b: Pose, f: number): Pose
	local out = {}
	for k, v in a do
		out[k] = v:Lerp(get(b, k), f)
	end
	for k, v in b do
		if not a[k] then
			out[k] = Vector3.zero:Lerp(v, f)
		end
	end
	return out
end

-- Locomotion poses ------------------------------------------------------------------------

local function idlePose(t: number): Pose
	local b = math.sin(t * 1.7)
	return {
		Waist = V(1.5 * b, 0, 0),
		Neck = V(-1.2 * b, 0, 0),
		RightShoulder = V(0, 0, 3 + b),
		LeftShoulder = V(0, 0, -3 - b),
		RightElbow = V(6 + b, 0, 0),
		LeftElbow = V(6 + b, 0, 0),
		RootPos = V(0, -0.02 * (b + 1), 0),
	}
end

-- One stride cycle. run: 0 = walking, 1 = running (bigger, faster, leaning in).
local function walkPose(phase: number, run: number): Pose
	local s, c = math.sin(phase), math.cos(phase)
	local amp = 32 + 18 * run
	local arm = amp * (0.55 + 0.15 * run)
	local bob = 0.12 + 0.12 * run
	local swingR = math.max(0, c) -- right leg swinging forward
	local swingL = math.max(0, -c)
	return {
		RightHip = V(amp * s, 0, 0),
		LeftHip = V(-amp * s, 0, 0),
		RightKnee = V(-6 - amp * (1.1 + 0.5 * run) * swingR, 0, 0),
		LeftKnee = V(-6 - amp * (1.1 + 0.5 * run) * swingL, 0, 0),
		RightAnkle = V(0.4 * amp * s, 0, 0),
		LeftAnkle = V(-0.4 * amp * s, 0, 0),
		RightShoulder = V(-arm * s, 0, 4),
		LeftShoulder = V(arm * s, 0, -4),
		RightElbow = V(12 + 50 * run + 0.4 * arm * math.max(0, -s), 0, 0),
		LeftElbow = V(12 + 50 * run + 0.4 * arm * math.max(0, s), 0, 0),
		Root = V(-3 - 8 * run, 6 * s, 0),
		Waist = V(-1 - 3 * run, -9 * s, 0),
		Neck = V(1 + 3 * run, 3 * s, 0),
		RootPos = V(0, bob * (math.abs(c) - 0.6), 0),
	}
end

-- Tidebound's own run (replaces Roblox's default run on the ground): a springy,
-- cartoon jog with the chest leaning into it, bent arms pumping hard against the
-- legs, high knees on the forward leg, a little hop at each footfall and the head
-- held up and steady.
local function runPose(phase: number): Pose
	local s, c = math.sin(phase), math.cos(phase)
	local fwdR = math.max(0, c) -- right leg coming through
	local fwdL = math.max(0, -c)
	local hop = math.abs(math.sin(phase)) -- 0 at each footfall, 1 mid-stride
	return {
		Root = V(-12, 7 * s, 0),
		Waist = V(-4 - 2 * hop, -13 * s, 0),
		Neck = V(10 + 2 * hop, 6 * s, 0),
		RightHip = V(52 * s + 6, 0, 0),
		LeftHip = V(-52 * s + 6, 0, 0),
		RightKnee = V(-14 - 78 * fwdR - 22 * fwdL, 0, 0),
		LeftKnee = V(-14 - 78 * fwdL - 22 * fwdR, 0, 0),
		RightAnkle = V(18 * s - 6 * fwdL, 0, 0),
		LeftAnkle = V(-18 * s - 6 * fwdR, 0, 0),
		RightShoulder = V(-58 * s + 8, 0, 8),
		LeftShoulder = V(58 * s + 8, 0, -8),
		RightElbow = V(82 + 14 * math.max(0, s), 0, 0),
		LeftElbow = V(82 + 14 * math.max(0, -s), 0, 0),
		RightWrist = V(-10, 0, 0),
		LeftWrist = V(-10, 0, 0),
		RootPos = V(0, 0.14 * hop + 0.04, 0), -- feet meet the ground at each footfall (was 0.32 * hop - 0.22, which sank them up to 0.33 studs in)
	}
end

local function airPose(rising: boolean): Pose
	if rising then
		return {
			RightHip = V(34, 0, 0), RightKnee = V(-56, 0, 0), LeftHip = V(-8, 0, 0), LeftKnee = V(-24, 0, 0),
			RightAnkle = V(-10, 0, 0), LeftAnkle = V(-14, 0, 0),
			RightShoulder = V(30, 0, 26), LeftShoulder = V(-10, 0, -30), RightElbow = V(30, 0, 0), LeftElbow = V(24, 0, 0),
			Waist = V(-4, 0, 0), Neck = V(4, 0, 0),
		}
	end
	return {
		RightHip = V(14, 0, 0), RightKnee = V(-22, 0, 0), LeftHip = V(6, 0, 0), LeftKnee = V(-12, 0, 0),
		RightAnkle = V(8, 0, 0), LeftAnkle = V(8, 0, 0),
		RightShoulder = V(14, 0, 58), LeftShoulder = V(14, 0, -58), RightElbow = V(18, 0, 0), LeftElbow = V(18, 0, 0),
		Waist = V(4, 0, 0), Neck = V(6, 0, 0),
	}
end

-- Gliding: arms spread wide like wings, body tipped forward, legs trailing.
local function glidePose(t: number): Pose
	local sway = math.sin(t * 2.2) * 6
	return {
		Root = V(-38, 0, sway * 0.5), Waist = V(-8, 0, 0), Neck = V(24, 0, 0),
		RightShoulder = V(0, 0, 88 + sway), LeftShoulder = V(0, 0, -88 + sway),
		RightElbow = V(6, 0, 0), LeftElbow = V(6, 0, 0),
		RightHip = V(-14, 0, 6), LeftHip = V(-10, 0, -6), RightKnee = V(-18, 0, 0), LeftKnee = V(-12, 0, 0),
		RightAnkle = V(-30, 0, 0), LeftAnkle = V(-30, 0, 0),
	}
end

-- Swimming: lying flat in the water, front crawl arms and a flutter kick; treading
-- water upright-ish when not moving.
local function swimPose(t: number, moving: number): Pose
	local stroke = t * 5
	local kick = math.sin(t * 10) * 22
	local lie = -20 - 62 * moving
	return {
		Root = V(lie, 0, math.sin(stroke) * 8 * moving), Neck = V(30 * moving, 0, 0),
		RightShoulder = V(90 + math.sin(stroke) * 90 * moving, 0, 10 + 30 * (1 - moving)), LeftShoulder = V(90 + math.sin(stroke + math.pi) * 90 * moving, 0, -10 - 30 * (1 - moving)),
		RightElbow = V(20 + math.max(0, math.cos(stroke)) * 40, 0, 0), LeftElbow = V(20 + math.max(0, math.cos(stroke + math.pi)) * 40, 0, 0),
		RightHip = V(kick, 0, 0), LeftHip = V(-kick, 0, 0), RightKnee = V(-10 - math.max(0, kick) * 0.6, 0, 0), LeftKnee = V(-10 - math.max(0, -kick) * 0.6, 0, 0),
		RightAnkle = V(-40, 0, 0), LeftAnkle = V(-40, 0, 0),
	}
end

-- Sampling one-off animations -----------------------------------------------------------

-- The angle a key gives joint j: its own, or (when the key leaves the joint out) the
-- body's pose underneath for arm joints and nothing extra for the rest.
local function keyValue(key: Key, j: string, under: Pose, abs: boolean): Vector3
	local p = key.pose
	if p and p[j] then
		return p[j]
	end
	return if abs then get(under, j) else Vector3.zero
end

-- How fast joint j is moving as it passes key i (degrees a second). The first and last
-- keys, and keys marked stop, are passed at rest; the rest flow through (Catmull-Rom),
-- so a swing carries its speed from one key into the next instead of stopping dead
-- at every key, which is what made the old animations look stiff.
local function tangent(keys: { Key }, i: number, j: string, under: Pose, abs: boolean): Vector3
	local key = keys[i]
	if i == 1 or i == #keys or key.stop then
		return Vector3.zero
	end
	local p, q = keys[i - 1], keys[i + 1]
	return (keyValue(q, j, under, abs) - keyValue(p, j, under, abs)) / (q.t - p.t)
end

-- Samples keys on top of `under` along a smooth curve through every key. Absolute
-- joints blend from/to `under`; the rest (and every joint when `additive` is set) are
-- offsets that blend from/to zero.
local function sample(keys: { Key }, under: Pose, t: number, scale: number?, additive: boolean?): (Pose, boolean)
	local n = #keys
	if t >= keys[n].t then
		return under, true
	end
	local k = scale or 1
	local i = 1
	while i < n - 1 and t >= keys[i + 1].t do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local h = b.t - a.t
	local u = math.clamp((t - a.t) / h, 0, 1)
	local u2, u3 = u * u, u * u * u
	local h00, h10, h01, h11 = 2 * u3 - 3 * u2 + 1, u3 - 2 * u2 + u, -2 * u3 + 3 * u2, u3 - u2
	local out = table.clone(under)
	local joints = {}
	for _, key in keys do
		for j in key.pose or {} do
			joints[j] = true
		end
	end
	for j in joints do
		local abs = ABSOLUTE[j] == true and not additive
		local v = keyValue(a, j, under, abs) * h00 + tangent(keys, i, j, under, abs) * (h10 * h)
			+ keyValue(b, j, under, abs) * h01 + tangent(keys, i + 1, j, under, abs) * (h11 * h)
		out[j] = if abs then v else get(under, j) + v * k
	end
	return out, false
end

local function jointFrame(motor: any): CFrame
	-- The frame the Transform is applied in (C0 for a Motor6D, Attachment0 for a constraint).
	if motor:IsA("Motor6D") then
		return motor.C0
	end
	local a = motor.Attachment0
	return if a then a.CFrame else CFrame.identity
end

-- The Transform we last wrote to each joint.
local written: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

local function sameFrame(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-4 and a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

local function apply(character: Model, pose: Pose, weight: number?)
	local rootPos = get(pose, "RootPos")
	for joint, motor in motorsOf(character) do
		-- Only the joints this pose moves: the rest keep Roblox's own animation.
		if pose[joint] == nil and not (joint == "Root" and pose.RootPos) then
			continue
		end
		local base = baseC0[motor]
		if not base then
			base = jointFrame(motor)
			baseC0[motor] = base
		end
		local v = get(pose, joint)
		local cf = CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
		if joint == "Root" then
			-- RootPos is in the parent part's space; Transform works in the joint's frame.
			cf = CFrame.new(base:VectorToObjectSpace(rootPos)) * cf
		end
		if weight and weight < 1 then
			-- Blend over what is on the joint right now: Roblox's animation for this
			-- frame, rest (settle cleared our old value), or a layer we already put on
			-- this frame (the run under a fade).
			cf = motor.Transform:Lerp(cf, weight)
		end
		motor.Transform = cf
		written[motor] = cf
	end
end

-- Runs before any layer each frame. A joint Roblox's Animator didn't write this frame
-- (its idle and jump leave the Root alone) still holds what we wrote last frame.
-- Blending on top of that compounded frame after frame and left the body lowered and
-- leaning: after a jump, a run, or a swing with a tool in hand. The old fix only
-- caught it in some paths (a second layer in the same frame, a fade, or a joint whose
-- last write was a blend slipped past it), so now every stale joint goes back to rest
-- first and each frame starts from Roblox's pose and nothing else.
local function settle(character: Model)
	for _, motor in motorsOf(character) do
		local mine = written[motor]
		if mine and sameFrame(motor.Transform, mine) then
			motor.Transform = CFrame.identity
		end
		written[motor] = nil
	end
end

-- Watching for equipment changes -------------------------------------------------------

local function flash(model: Instance)
	local h = Instance.new("Highlight")
	h.Adornee = model
	h.FillColor = Color3.fromRGB(255, 244, 214)
	h.OutlineColor = Color3.fromRGB(255, 236, 180)
	h.FillTransparency = 0.35
	h.OutlineTransparency = 0.2
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	local tween = TweenService:Create(h, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FillTransparency = 1, OutlineTransparency = 1 })
	tween:Play()
	tween.Completed:Once(function()
		h:Destroy()
	end)
end

local function readArmour(folder: Instance): { [string]: string }
	local out = {}
	for _, piece in folder:GetChildren() do
		local slot, item = piece:GetAttribute("Slot"), piece:GetAttribute("ItemId")
		if typeof(slot) == "string" and typeof(item) == "string" then
			out[slot] = item
		end
	end
	return out
end

local function startAction(s: State, name: string)
	-- Start from wherever the arm is right now (mid-swing, mid-draw), not from rest,
	-- so a new action never snaps the arm.
	s.action = { name = name, start = os.clock(), from = s.last }
end

local function watchEquipment(character: Model, s: State, now: number)
	local settled = now - s.born > 1.5 -- don't animate the gear you spawn with

	local held = character:FindFirstChild("HeldItem")
	local heldId = held and held:GetAttribute("ItemId")
	heldId = if typeof(heldId) == "string" then heldId else nil
	if heldId ~= s.held then
		if settled and not s.action then
			startAction(s, if heldId then "draw" else "stow")
		end
		s.held = heldId
	end

	local folder = character:FindFirstChild("Armour")
	if folder ~= s.armourFolder then
		s.armourFolder = folder
		local now_ = if folder then readArmour(folder) else {}
		local before = s.armour or {}
		s.armour = now_
		if settled then
			for _, slot in DRESS_ORDER do
				if now_[slot] and now_[slot] ~= before[slot] then
					startAction(s, "dress_" .. slot)
					break
				end
			end
			if folder then
				for _, piece in folder:GetChildren() do
					local slot = piece:GetAttribute("Slot")
					if typeof(slot) == "string" and now_[slot] ~= before[slot] then
						flash(piece)
					end
				end
			end
		end
	end
end

-- Per-frame update --------------------------------------------------------------------------

local function step(player: Player, character: Model, s: State, now: number, dt: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end

	-- Movement.
	local vel = root.AssemblyLinearVelocity
	local flat = Vector3.new(vel.X, 0, vel.Z).Magnitude
	s.speed += (flat - s.speed) * math.min(1, dt * 10)
	local inAir
	if player == Players.LocalPlayer then
		inAir = humanoid.FloorMaterial == Enum.Material.Air
	else
		inAir = math.abs(vel.Y) > 7
	end
	if inAir and not s.airborne then
		s.airborne = true
		s.airSince = now
	elseif not inAir and s.airborne then
		s.airborne = false
		if now - s.airSince > 0.25 and not s.react then
			s.react = { name = "land", start = now, scale = math.clamp(s.fallSpeed / 50, 0.35, 1) }
		end
	end
	if inAir then
		s.fallSpeed = math.max(0, -vel.Y)
	end
	local airTarget = if s.airborne and now - s.airSince > 0.08 then 1 else 0
	s.air += (airTarget - s.air) * math.min(1, dt * 12)

	-- Hurt flinch.
	local hp = humanoid.Health
	if s.health and hp < s.health - 0.5 and hp > 0 then
		s.react = { name = "hurt", start = now, scale = 1 }
	end
	s.health = hp

	watchEquipment(character, s, now)
	settle(character)

	-- Running on the ground is our own (runPose); idle, jumping, swimming and climbing
	-- stay Roblox's default animations. The run fades in and out over Roblox's pose.
	local state = humanoid:GetState()
	local grounded = not s.airborne and state ~= Enum.HumanoidStateType.Swimming and state ~= Enum.HumanoidStateType.Climbing and state ~= Enum.HumanoidStateType.Seated
	local runTarget = if grounded and s.speed > 1.5 then math.clamp((s.speed - 1.5) / 5, 0, 1) else 0
	s.run = (s.run or 0) + (runTarget - (s.run or 0)) * math.min(1, dt * 10)
	if s.run > 0.01 then
		-- About one full stride (two steps) per 7.5 studs.
		s.phase += dt * math.max(s.speed, 6) / 7.5 * math.pi * 2
		apply(character, runPose(s.phase), s.run)
	end

	-- Falling for a while spreads your arms (pose only: the fall speed is untouched).
	-- Only a real drop (not a jump that lands a little lower), and it lets go fast on
	-- landing: it tips the whole body forward from the hips, which read as the player
	-- dropping into the ground for half a second after a jump.
	local falling = s.airborne and now - s.airSince > 0.9 and vel.Y < -35 and state == Enum.HumanoidStateType.Freefall
	s.glide = (s.glide or 0) + ((if falling then 1 else 0) - (s.glide or 0)) * math.min(1, dt * (if falling then 6 else 20))
	if s.glide > 0.01 then
		apply(character, glidePose(now), s.glide)
	end
	-- Swimming: lie flat and crawl.
	local swimming = state == Enum.HumanoidStateType.Swimming
	s.swim = (s.swim or 0) + ((if swimming then 1 else 0) - (s.swim or 0)) * math.min(1, dt * 5)
	if s.swim > 0.01 then
		apply(character, swimPose(now, math.clamp(s.speed / 8, 0, 1)), s.swim)
	end

	-- The tool-holding arm and one-off actions go on top, on just the joints they use.
	-- The held arm breathes with the idle and swings a little with your stride.
	local pose: Pose = {}
	local crossbow = s.held and Items[s.held] and Items[s.held].crossbow == true
	if crossbow then
		pose = table.clone(carry)
		pose.Waist = V(0,-46,0)
		pose.Neck = V(-3,46,0)
		pose.RootPos = V(0,0.014*math.sin(now*2.1),0)
	elseif character:FindFirstChild("HeldItem") then
		local b = math.sin(now * 1.7)
		local r = s.run or 0
		local stride = math.sin(s.phase) * r
		pose.RightShoulder = HOLD.RightShoulder + V(1.5 * b - 14 * stride, 0, 0.8 * b + 3 * r)
		pose.RightElbow = HOLD.RightElbow + V(b + 20 * r + 8 * math.max(0, stride), 0, 0)
	end

	-- 3. One-off action, blended in from the pose the arm was in when it started.
	local a = s.action
	if a then
		local keys = if crossbow and a.name == "shoot" then crossbowShot else ANIMS[a.name]
		local t = now - a.start
		local out, done = sample(keys, pose, t)
		if done then
			s.action = nil
		else
			local from = a.from
			if from and t < BLEND_IN then
				local f = smooth(t / BLEND_IN)
				for j, v in out do
					local was = from[j]
					if was then
						out[j] = was:Lerp(v, f)
					end
				end
			end
			pose = out
		end
	end

	-- Studio only: hold an action at one moment to look at it, e.g. set the
	-- character's PosePreview attribute to "slash@0.15".
	if RunService:IsStudio() then
		local preview = character:GetAttribute("PosePreview")
		if type(preview) == "string" then
			local name, t = string.match(preview, "^([%w_]+)@([%d%.]+)$")
			if name and ANIMS[name] then
				pose = (sample(if crossbow and name == "shoot" then crossbowShot else ANIMS[name], pose, tonumber(t) :: number))
			end
		end
	end

	apply(character, pose)

	-- Joints that were posed last frame and aren't now (an action ended with no tool
	-- in hand, or the tool was put away) ease back into Roblox's pose instead of
	-- snapping to it.
	local fade = s.fade or {}
	s.fade = fade
	for j, v in s.last or {} do
		if pose[j] == nil and JOINTS[j] then
			fade[j] = { v = v, w = 1 }
		end
	end
	for j, f in fade do
		if pose[j] ~= nil then
			fade[j] = nil
		else
			f.w -= dt / FADE_OUT
			if f.w <= 0 then
				fade[j] = nil
			else
				apply(character, { [j] = f.v }, smooth(f.w))
			end
		end
	end
	s.last = pose
end

-- Public -------------------------------------------------------------------------------------

function Anim.play(character: Model?, name: string, contact: Vector3?, useId: string?)
	if character and ANIMS[name] then
		local state = stateOf(character)
		startAction(state, name)
		if state.action then
			state.action.contact = contact
			state.action.useId = useId
		end
	end
end

-- How long an animation lasts, in seconds.
function Anim.length(name: string): number
	local keys = ANIMS[name]
	return if keys then keys[#keys].t else 0
end

function Anim.isPlaying(character: Model?): boolean
	local s = character and states[character]
	return s ~= nil and s.action ~= nil
end

function Anim.start()
	require(script.Parent.FirstPerson)(function(character)
		local state = states[character]
		local action = state and state.action
		if action then
			return action.name, (os.clock() - action.start) / Anim.length(action.name), action.contact, action.useId
		end
		return "", 0
	end)
	local last = os.clock()
	-- PreSimulation runs after the Animator has written its own Transforms, so ours win.
	RunService.PreSimulation:Connect(function()
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		last = now
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character and character.Parent then
				step(player, character, stateOf(character), now, dt)
			end
		end
	end)
end

return Anim
