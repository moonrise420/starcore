-- StarCore: the view on board of a flying ship goes with the ship (player setting starcore_view_ship, off by default).
-- Walking in a ship that climbs, dives or banks, the game keeps everybody level with the world: the floor and the walls
-- stood slanted in the picture. With the setting on, the view pitches and rolls with the deck instead - floor and walls stay
-- straight, the world outside tilts.
--
-- How: the look is kept in the ship's own frame (pitch and yaw against the deck). Each move the mouse's change is added to it
-- and the look is turned back into the world: that way is where the player aims (the game's view angles - so shots, the
-- physgun and Use go where the middle of the screen is), and the picture gets the same way plus the ship's roll. The eyes
-- stand on the deck: from the feet along the ship's up. The body itself stays upright (the game's player box cannot tilt).
-- The ship's frame: a SpaceGrid hull's own (the deck is its floor), else the frame the helm keeps level (NW starcore_level,
-- sv_helm.lua). Going on and off board the tilt is eased in and out over a third of a second.
local cv = CreateClientConVar("starcore_view_ship", "0", true, false, "StarCore: walking in a flying ship, the view tilts with the ship - floor and walls stay straight (1) or the view stays level with the world (0)", 0, 1)

local EASE = 0.3   -- seconds to ease the tilt in and out

-- the ship's frame right now (as drawn), or nil
local function deckFrame(core)
	if core:GetClass() == "spacegrid_hull" then return core:GetAngles() end
	local named = core:GetNWEntity("starcore_walk_on")
	if IsValid(named) and named:GetClass() == "spacegrid_hull" then return named:GetAngles() end
	local lv = core:GetNWAngle("starcore_level", false)
	if lv == false then return nil end
	return core:LocalToWorldAngles(lv)
end

-- the ship's frame at the last picture: the moves use it, so the aim is set against the ship as the player saw it. (Asked at the
-- move, the ship was a step further on than in the picture - on a server in a turn the middle of the screen was up to 4 degrees
-- off the aim, shipview at 100 ms. Each picture from the aim instead wobbled up to 5 degrees against the ship.)
local drawnQ, drawnT
local function frameNow(ply, atPicture)
	if not cv:GetBool() or not IsValid(ply) or not ply:Alive() or ply:InVehicle() or ply:GetMoveType() ~= MOVETYPE_WALK or ply:GetViewEntity() ~= ply then return nil end
	local walk = GetConVar("starcore_walk")
	if not (StarCore.WalkShipOf and walk and walk:GetBool()) then return nil end
	local core = StarCore.WalkShipOf(ply)
	if not IsValid(core) then return nil end
	if atPicture and drawnQ and RealTime() - drawnT < 0.1 then return drawnQ end
	return deckFrame(core)
end

-- the frame the view uses: the ship's heading (its forward along the deck) and its up - the up followed softly, both eased
-- from / back to the world's. Kept as directions, not angles: one ship's place can come as two sets of angles (pitch past 90
-- written as yaw + 180, pitch and roll turned over) - followed as angles, the heading jumped while the tilt glided after it,
-- and the view twisted for a tenth of a second: rare bursts of shake on a ship of props (the release chat's rcview, 11-27).
-- (the up follows in about a tenth of a second: a ship of props shakes a little on its welds in a boost, and the eyes, 64
-- units up along the deck's up, shook with it - up to 8 units a frame. A real climb or roll still comes through at once)
local fwdS, upS, weight, lastT = Vector(1, 0, 0), Vector(0, 0, 1), 0, nil
local rel, lastSet   -- the look in the frame (pitch, yaw); the view angles set at the last move
local frame          -- the frame of this frame (world angles), or nil when the view is level
-- (counts for the tests: how often the ship was found and lost, how far the view's up and the ship's own up went in one go)
StarCore.ShipViewStats = { found = 0, lost = 0, tiltStep = 0, rawStep = 0, n = 0 }
local wasQ, lastRawUp
local function degBetween(a, b) return math.deg(math.acos(math.Clamp(a:Dot(b), -1, 1))) end
local function update(ply, atPicture)
	local now = RealTime()
	local dt = lastT and math.Clamp(now - lastT, 0, 0.1) or 0
	lastT = now
	local q = frameNow(ply, atPicture)
	if not atPicture then drawnQ, drawnT = q, now end
	local st = StarCore.ShipViewStats
	local upWas = frame and frame:Up() or nil
	if not atPicture and cv:GetBool() then
		st.n = st.n + 1
		if q and not wasQ then st.found = st.found + 1 elseif wasQ and not q then st.lost = st.lost + 1 end
		wasQ = q ~= nil
		if q and lastRawUp then st.rawStep = math.max(st.rawStep, degBetween(q:Up(), lastRawUp)) end
		lastRawUp = q and q:Up() or nil
	end
	if q then
		local up = q:Up()
		if weight > 0 and dt > 0 then
			local u = upS + (up - upS) * (1 - math.exp(-dt / 0.08))
			upS = u:LengthSqr() > 1e-6 and u:GetNormalized() or up
		else
			upS = up
		end
		fwdS = q:Forward()
		weight = math.min(1, weight + dt / EASE)
	else
		weight = math.max(0, weight - dt / EASE)
	end
	if weight <= 0 then frame = nil return nil end
	-- (eased in or out: between the world's up and the ship's; half way to upside down, the ship's)
	local u = Vector(0, 0, 1) * (1 - weight) + upS * weight
	if u:LengthSqr() < 1e-4 then u = Vector(upS) end
	u:Normalize()
	local f = fwdS - u * fwdS:Dot(u)
	if f:LengthSqr() < 1e-4 then f = u:Angle():Up() end
	f:Normalize()
	frame = f:AngleEx(u)
	if not atPicture and upWas then st.tiltStep = math.max(st.tiltStep, degBetween(frame:Up(), upWas)) end
	return frame
end
-- the view's angles in the world for the look rel in frame f (with the ship's roll)
local function viewOf(f, r)
	local _, v = LocalToWorld(vector_origin, Angle(r.p, r.y, 0), vector_origin, f)
	return v
end
-- the game's view angles for it: the same way, no roll (a player's view angles take none)
local function aimOf(v)
	local a = v:Forward():Angle()
	return Angle(math.Clamp(math.NormalizeAngle(a.p), -89, 89), math.NormalizeAngle(a.y), 0)
end

local function move(cmd)
	local ply = LocalPlayer()
	local f = update(ply, true)
	if not f then rel, lastSet = nil, nil return false end
	local cur = cmd:GetViewAngles()
	if not rel or not lastSet then
		local _, r = WorldToLocal(vector_origin, cur, vector_origin, f)
		rel = Angle(math.Clamp(math.NormalizeAngle(r.p), -89, 89), r.y, 0)
	else
		-- (what the mouse turned since the last move, as the game added it to the view angles)
		rel.p = math.Clamp(rel.p + math.AngleDifference(cur.p, lastSet.p), -89, 89)
		rel.y = math.NormalizeAngle(rel.y + math.AngleDifference(cur.y, lastSet.y))
	end
	local a = aimOf(viewOf(f, rel))
	cmd:SetViewAngles(a)
	lastSet = a
	return true
end

-- StarCore's own turn of the view with the ship (sh_walk.lua): with the view in the ship's frame the ship's turn is in it
-- already. Its turn is still taken (so none is left over for later) and undone while this view is on.
local function wrapMove()
	local t = hook.GetTable().CreateMove
	local orig = t and t["StarCore.WalkTurn"]
	hook.Add("CreateMove", "StarCore.WalkTurn", function(cmd)
		local before = cmd:GetViewAngles()
		if orig then orig(cmd) end
		if cv:GetBool() or rel then
			local after = cmd:GetViewAngles()
			cmd:SetViewAngles(before)
			if not move(cmd) then cmd:SetViewAngles(after) end   -- (not aboard, or eased out: as without it)
		end
	end)
end

-- the picture: StarCore's own place for the eyes first (on a server it puts them where he stands on the ship as drawn), then
-- the eyes stand on the deck and look along the look with the ship's roll
local shown   -- { frame, eye (old), eye (new), view } of this frame, for the arms
local function view(ply, origin, angles, fov, znear, zfar)
	if ply ~= LocalPlayer() or not rel then return nil end
	update(ply)   -- (the ship as drawn in this very frame)
	if not frame then return nil end
	local off = ply:GetCurrentViewOffset()
	local up = frame:Up()
	local feet = origin - off
	local eye = feet + up * off.z
	local v = viewOf(frame, rel)
	-- (the kick of a shot or a hit, as the game puts it into the view)
	local punch = ply:GetViewPunchAngles()
	if punch and (punch.p ~= 0 or punch.y ~= 0 or punch.r ~= 0) then
		local _, pv = LocalToWorld(vector_origin, punch, vector_origin, v)
		v = pv
	end
	shown = { n = FrameNumber(), from = Vector(origin), eye = eye, view = v, level = Angle(angles.p, angles.y, angles.r) }
	if GAMEMODE and GAMEMODE.CalcView then return GAMEMODE:CalcView(ply, eye, v, fov, znear, zfar) end
	return { origin = eye, angles = v, fov = fov, znear = znear, zfar = zfar }
end
local function wrapView()
	local t = hook.GetTable().CalcView
	local orig = t and t["StarCore.Walk"]
	hook.Add("CalcView", "StarCore.Walk", function(ply, origin, angles, fov, znear, zfar)
		local r = orig and orig(ply, origin, angles, fov, znear, zfar)
		if r ~= nil then return r end
		return view(ply, origin, angles, fov, znear, zfar)
	end)
	-- the arms turn with the view
	local tv = hook.GetTable().CalcViewModelView
	local origVM = tv and tv["StarCore.Walk"]
	hook.Add("CalcViewModelView", "StarCore.Walk", function(wep, vm, oldPos, oldAng, pos, ang)
		local p, a = nil, nil
		if origVM then p, a = origVM(wep, vm, oldPos, oldAng, pos, ang) end
		if not (frame and rel and shown and shown.n == FrameNumber()) then return p, a end
		local lp, la = WorldToLocal(p or pos, a or ang, shown.from, shown.level)
		return LocalToWorld(lp, la, shown.eye, shown.view)
	end)
end

-- after sh_walk.lua has made its hooks (it is loaded before the client files)
wrapMove()
wrapView()
