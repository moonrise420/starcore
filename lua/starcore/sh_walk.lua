-- StarCore: walk inside a moving ship. Normally GMod players slide off moving props; here everyone inside a flying
-- StarCore ship moves with it (position and turning), on server and client alike (prediction), so you can walk
-- around the bridge while the ship flies. Turned off with starcore_walk 0 (server).
local cvWalk = CreateConVar("starcore_walk", "1", { FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY }, "Players move along with flying StarCore ships", 0, 1)

local function inside(core, pos)
	local mins, maxs = core:GetNWVector("starcore_lmins"), core:GetNWVector("starcore_lmaxs")
	if core:GetClass() == "spacegrid_hull" then mins, maxs = core:OBBMins(), core:OBBMaxs() end
	if mins == maxs then return false end
	local l = core:WorldToLocal(pos + Vector(0, 0, 8))
	return l.x >= mins.x - 16 and l.x <= maxs.x + 16 and l.y >= mins.y - 16 and l.y <= maxs.y + 16 and l.z >= mins.z - 16 and l.z <= maxs.z + 96
end

-- (test deckflight on the server: the view jumped 65-115 units at the top of a lift in a turning SpaceGrid ship - the core's
-- box is the box of the parts welded to it, and on a SpaceGrid ship that left out the hull's far end: the lift stood
-- 35-65 units outside it, so the walk code let go of him there. The hull's own box holds every part.)
-- (SpaceGrid's on a server: the hall a player stood in was taken off in flight - SpaceGrid gave him the ship's speed, but the
-- core's box is the ship as it was until it looks again: carried on for a quarter second, the ship's speed taken off him,
-- then let go standing still in the air. For a second after SpaceGrid lets go of him (NW2 "StarCoreLetGo" = that core,
-- until "StarCoreLetGoT") only the hull's own box, made anew at once, counts.)
local function inShip(core, pos, ply)
	local off = ply and ply:GetNW2Entity("StarCoreLetGo") == core and ply:GetNW2Float("StarCoreLetGoT") > CurTime()
	if not off and inside(core, pos) then return true end
	local body = core:GetClass() == "starcore" and core:GetNWEntity("starcore_walk_on")
	return IsValid(body) and body:GetClass() == "spacegrid_hull" and inside(body, pos) or false
end

-- has it moved since it was looked at last (a few times a second)? Faster than about 30 units a second
local function moving(e)
	local now = CurTime()
	if not e.StarCoreWalkSeen or now - e.StarCoreWalkSeen > 1 then e.StarCoreWalkSeen, e.StarCoreWalkAt, e.StarCoreWalkMoves = now, e:GetPos(), true
	elseif now - e.StarCoreWalkSeen >= 0.2 then
		e.StarCoreWalkMoves = e:GetPos():DistToSqr(e.StarCoreWalkAt) > (30 * (now - e.StarCoreWalkSeen)) ^ 2
		e.StarCoreWalkSeen, e.StarCoreWalkAt = now, e:GetPos()
	end
	return e.StarCoreWalkMoves
end

-- which ship is this player in (checked 4 times a second)
-- (engine off or the core gone in full flight, the ship went on and whoever stood in it was left in the air, 4000 units
-- behind. Who was carried is carried on until the ship stands still or he is out of it; with the core gone, by the body
-- the ship named.) After some ticks
-- without a move of his the game puts him back to where his last one ended in the world: on a ship at 1270 a second 76 units
-- and more behind the place he had been carried on to, too far for the limits below - for a tick he was 96 units off on the
-- deck (propseat on a server). On the way between the two it is that, not a jump or a Stargate. (`at`: where he
-- should be and the end of his last move; `old`: just come aboard and not moved since, where he was before that)
local function putBack(at, now)
	local from = at.from
	if not from then return false end
	if at.old and at.old:DistToSqr(now) < 16 * 16 then return true end
	local way = at.pos - from
	local len = way:LengthSqr()
	if len < 1 or len > 3000 * 3000 then return false end
	return (from + way * math.Clamp((now - from):Dot(way) / len, 0, 1)):DistToSqr(now) < 16 * 16
end
-- (a jump of his own since he was carried on last. Put back after half a dozen ticks and more without a move he is over 150 units
-- away as well: taken for a jump he was let go, out of the hall, and fell; rcstall on a server)
local function jumpedOff(ply, here)
	if not ply.StarCoreWalkSpot or here:DistToSqr(ply.StarCoreWalkSpot) <= 150 * 150 then return false end
	local at = ply.StarCoreEnd or ply.StarCoreWalkEnd
	return not (at and putBack(at, here))
end
local function shipOf(ply)
	-- (who jumped - a Stargate, rings, beaming - is looked at again at once: for up to 0.25 s the ship left behind still took them
	-- along, out of the one they had come into or behind its gate)
	local here = ply:GetPos()
	if ply.StarCoreWalkSpot and here:DistToSqr(ply.StarCoreWalkSpot) > 150 * 150 then
		if jumpedOff(ply, here) then ply.StarCoreWalkCheck, ply.StarCoreEnd = 0, nil
		else here = (ply.StarCoreEnd or ply.StarCoreWalkEnd).pos end   -- (looked at where he is on the ship)
	end
	ply.StarCoreWalkSpot = here
	-- (a core that is gone: looked at again at once, or the ship is a step of 0.25 s away)
	if (ply.StarCoreWalkCheck or 0) > CurTime() and (ply.StarCoreWalkCore == nil or IsValid(ply.StarCoreWalkCore)) then return ply.StarCoreWalkCore end
	ply.StarCoreWalkCheck = CurTime() + 0.25
	local found
	for _, c in ipairs(ents.FindByClass("starcore")) do
		if c:GetNWBool("starcore_hover") and inShip(c, here, ply) then found = c break end
	end
	if found then
		local named = found:GetNWEntity("starcore_walk_on")
		ply.StarCoreWalkBody = IsValid(named) and named or nil
		moving(found)
	else
		local was, body = ply.StarCoreWalkCore, ply.StarCoreWalkBody
		-- (a SpaceGrid piece without a core, cut off in flight, carries who stands in it: SpaceGrid names it, NW2 "StarCoreLetGoTo"
		-- on a server: nothing carried him, the piece flew off under him)
		local to = ply:GetNW2Entity("StarCoreLetGoTo")
		if IsValid(to) and ply:GetNW2Float("StarCoreLetGoT") > CurTime() then was, body = nil, to end
		if IsValid(was) and was:GetClass() == "starcore" then
			if inShip(was, here, ply) and moving(was) then found = was end
		elseif IsValid(body) and body:GetClass() == "spacegrid_hull" and inside(body, here) and moving(body) then found, ply.StarCoreWalkBody = body, body end
		if not found then ply.StarCoreWalkBody = nil end
	end
	ply.StarCoreWalkCore = found
	return found
end
local function walkBody(core)
	if core:GetClass() == "spacegrid_hull" then return core end
	local named = core:GetNWEntity("starcore_walk_on")
	if IsValid(named) then return named end
end

StarCore.WalkShipOf = shipOf

-- A ship that names the body one stands on (SpaceGrid's hull, NW "starcore_walk_on"): carried before the player's own step
-- (carried along after it, he took every step from where the deck had been - the deck that moved was in his feet or a wall
-- in his side, and he could hardly walk in flight). A ship of props: after it, as ever - its deck is a moving body that
-- pushes by itself, and carried before the step a climbing one crushed and threw who stood on it.
--
local function carry(ply, mv, before)
	if not cvWalk:GetBool() or ply:InVehicle() or ply:GetMoveType() ~= MOVETYPE_WALK then ply.StarCoreWalkLast = nil return end
	local core = shipOf(ply)
	if not IsValid(core) then ply.StarCoreWalkLast = nil return end
	local base = walkBody(core)
	local named = base ~= nil
	if named ~= before then
		-- (a deck of props in flight: between two moves the game's physics shifts whoever walks on it by 3 units towards the flight,
		-- 177 units in 3 seconds and over the edge. Where his move ended is where the next begins)
		local at, g = ply.StarCoreWalkEnd, ply:GetGroundEntity()
		if not named and at and at.core == core and (g == NULL or IsValid(g) and (g == core or StarCore.PartCore and StarCore.PartCore[g] == core)) then
			-- (only sideways: the same shift lifts his feet out of a deck that leans or climbs; 3 a tick, so more after a gap)
			local p = core:GetPhysicsObject()
			if core:GetVelocity():LengthSqr() > 100 * 100 or IsValid(p) and p:GetAngleVelocity():LengthSqr() > 10 * 10 then
				local d = mv:GetOrigin() - at.pos
				d.z = 0
				local far = 8 * math.Clamp(engine.TickCount() - (ply.StarCoreWalkTick or 0), 1, 10)
				local back = d:LengthSqr() > 0.01 and d:LengthSqr() < far * far
				-- (now and then it shifts him by the ship's own way of a tick on top, 24 units in boost, or by one too little: taken back
				-- too, unless there is something where he was)
				if not back and d:LengthSqr() > 0.01 then
					local way = (IsValid(p) and p:GetVelocityAtPoint(at.pos) or core:GetVelocity()) * engine.TickInterval()
					way.z = 0
					for n = -2, 2 do
						if n ~= 0 and (d - way * n):LengthSqr() < far * far then
							local to = mv:GetOrigin() - d + way + Vector(0, 0, 1)
							local mins, maxs = ply:GetHull()
							if ply:Crouching() then mins, maxs = ply:GetHullDuck() end
							back = not util.TraceHull({ start = to, endpos = to, mins = mins, maxs = maxs, mask = MASK_PLAYERSOLID, filter = ply }).StartSolid
							break
						end
					end
				end
				if not back and d:LengthSqr() > 0.01 and putBack(at, mv:GetOrigin()) then back = true end
				if back then mv:SetOrigin(mv:GetOrigin() - d) end
				-- (and the speed it gives him: walking against a seat on the deck, up to 470 of the ship's 1600 in one go and a hop up, and in
				-- the air nothing slows that down - off the deck. Small, or along the flight; not what came with a hit or from a lift)
				if at.vel and (ply.StarCoreHit or 0) < at.tick and (ply.SGLifted or 0) < at.tick then
					local dv, sv = mv:GetVelocity() - at.vel, IsValid(p) and p:GetVelocityAtPoint(at.pos) or core:GetVelocity()
					local much, fast = dv:Length(), sv:Length()
					local hard = engine.TickCount() - at.tick > 1 and 700 or 150
					if much > 0.1 and (much < hard or much < fast * 1.5 and math.abs(dv:Dot(sv)) > 0.5 * much * fast) then mv:SetVelocity(at.vel) end
				end
			end
			-- (a seat or a crate shakes by a hair against the deck, hovering too, and he stands in it by a hair: held fast, no step in any
			-- direction until the game itself finds a free place, a third of a second and more. Who wants to walk is set free at once)
			if (mv:GetForwardSpeed() ~= 0 or mv:GetSideSpeed() ~= 0) then
				local mins, maxs = ply:GetHull()
				if ply:Crouching() then mins, maxs = ply:GetHullDuck() end
				local o = mv:GetOrigin()
				local tr = { start = o, endpos = o, mins = mins, maxs = maxs, mask = MASK_PLAYERSOLID, filter = ply }
				local function free(to) tr.start, tr.endpos = to, to return not util.TraceHull(tr).StartSolid end
				if not free(o) then
					local yaw = Angle(0, mv:GetAngles().y, 0)
					local wish = (yaw:Forward() * mv:GetForwardSpeed() + yaw:Right() * mv:GetSideSpeed()):Angle().y
					local to
					for _, up in ipairs({ 0.5, 2 }) do if not to and free(o + Vector(0, 0, up)) then to = o + Vector(0, 0, up) end end
					for _, far2 in ipairs({ 0.5, 1.5, 4 }) do
						for _, turn in ipairs({ 0, 45, -45, 90, -90, 135, -135, 180 }) do
							if to then break end
							-- (at the same height, and a little higher: a deck of props shakes too, and he stood in it by 0.2 as well)
							local s = o + Angle(0, wish + turn, 0):Forward() * far2 + Vector(0, 0, 0.1)
							if free(s) then to = s elseif free(s + Vector(0, 0, 0.5)) then to = s + Vector(0, 0, 0.5) end
						end
					end
					-- (further in, never through what is between)
					local mid = Vector(0, 0, (mins.z + maxs.z) / 2)
					for _, far2 in ipairs({ 8, 12, 18 }) do
						for _, turn in ipairs({ 0, 45, -45, 90, -90, 135, -135, 180 }) do
							if to then break end
							local s = o + Angle(0, wish + turn, 0):Forward() * far2 + Vector(0, 0, 0.1)
							if not free(s) then s = s + Vector(0, 0, 0.5) end
							if free(s) and not util.TraceLine({ start = o + mid, endpos = s + mid, mask = MASK_PLAYERSOLID, filter = ply }).Hit then to = s end
						end
					end
					-- (deep in it - come down on a seat after a jump: up onto it, if nothing is over his head)
					local top = o + Vector(0, 0, maxs.z)
					for _, up in ipairs({ 6, 12, 20, 30, 40 }) do
						if not to and free(o + Vector(0, 0, up)) and not util.TraceLine({ start = top, endpos = top + Vector(0, 0, up), mask = MASK_PLAYERSOLID, filter = ply }).Hit then to = o + Vector(0, 0, up) end
					end
					if to then mv:SetOrigin(to) end
				end
			end
		end
		return
	end
	if not named then base = core end
	local cp, ca = base:GetPos(), base:GetAngles()
	local last = ply.StarCoreWalkLast
	-- (between two moves the game's physics drags the player's body after the hull: it gives them a speed of their own and shifts
	-- them - a push every second step on a leaning deck, 430 units a second after a tick without a move, 144 sideways while
	-- walking: 60 units along the deck in a turn, jumps 190 units off, through a wall. Taken back for whoever is aboard, standing,
	-- walking or in the air; a push from outside is harder and stays, odd_jump, deckflight)
	local was = named and before and ply.StarCoreEnd
	-- (only while the ship moves or leans; not what came with a hit, or from a lift)
	if was and last and last.core == core and last.base == base and was.core == core and (ply.StarCoreHit or 0) < was.tick and (ply.SGLifted or 0) < was.tick
		and (cp:DistToSqr(last.pos) > 0.0025 or ca ~= last.ang or base:GetUp().z < 0.9999) then
		local gap = math.Clamp(engine.TickCount() - was.tick, 1, 10)
		local dv, dp = mv:GetVelocity() - was.vel, mv:GetOrigin() - was.pos
		local hard = (was.filled or gap > 1) and 700 or 150
		if dv:LengthSqr() > 0.01 and dv:LengthSqr() < hard * hard then mv:SetVelocity(was.vel) end
		local far = 8 * gap + (was.filled and 40 or 0)
		local g = ply:GetGroundEntity()   -- (a lift moves who stands on it)
		if (g == base or not IsValid(g)) and dp:LengthSqr() > 0.0001 and (dp:LengthSqr() < far * far or putBack(was, mv:GetOrigin())) then mv:SetOrigin(was.pos) end
	end
	ply.StarCoreEnd = nil
	if last and last.core == core and last.base == base then
		local origin = mv:GetOrigin()
		local lp = WorldToLocal(origin, Angle(), last.pos, last.ang)
		local np = LocalToWorld(lp, Angle(), cp, ca)
		local delta = np - origin
		-- a jump (teleport) moves people itself; only follow normal flight
		if delta:LengthSqr() > 1e-4 and delta:LengthSqr() < 300 * 300 then
			if named then
				-- (moved along with a deck that leans or climbs, the feet got into it - 5 units, for good)
				local to = origin + delta
				local mins, maxs = ply:GetHull()
				if ply:Crouching() then mins, maxs = ply:GetHullDuck() end
				if util.TraceHull({ start = to, endpos = to, mins = mins, maxs = maxs, mask = MASK_PLAYERSOLID, filter = ply }).StartSolid then
					-- (a wall that leans over him: a little towards the ship's middle)
					local mid = core == base and core:LocalToWorld(core:OBBCenter()) or core:LocalToWorld((core:GetNWVector("starcore_lmins") + core:GetNWVector("starcore_lmaxs")) / 2)
					local in2 = Vector(mid.x - to.x, mid.y - to.y, 0):GetNormalized()
					local found
					for _, d in ipairs({ 0, 4, 9, 16 }) do
						local at = to + in2 * d
						local tr = util.TraceHull({ start = at + Vector(0, 0, 14), endpos = at, mins = mins, maxs = maxs, mask = MASK_PLAYERSOLID, filter = ply })
						if not tr.StartSolid then delta = tr.HitPos - origin found = true break end
					end
					-- (a low cockpit that leans: no room for 14 up, and the wall is not on the far side from the ship's middle - he
					-- stood wedged and could not take a step. Any way that is free, the nearest first, never behind a wall)
					if not found and (ply.StarCoreWedged or 0) < CurTime() then
						local c = Vector(0, 0, (mins.z + maxs.z) / 2)
						for _, d in ipairs({ 0, 4, 9, 16, 24 }) do
							for turn = 0, d == 0 and 0 or 315, 45 do
								local at = to + Angle(0, in2:Angle().y + turn, 0):Forward() * d
								for _, up in ipairs({ 2, 6, 10 }) do
									local tr = util.TraceHull({ start = at + Vector(0, 0, up), endpos = at, mins = mins, maxs = maxs, mask = MASK_PLAYERSOLID, filter = ply })
									if not tr.StartSolid and not util.TraceLine({ start = to + c, endpos = tr.HitPos + c, mask = MASK_PLAYERSOLID, filter = ply }).Hit then delta = tr.HitPos - origin found = true break end
								end
								if found then break end
							end
							if found then break end
						end
						if not found then ply.StarCoreWedged = CurTime() + 0.1 end
					end
				end
			end
			mv:SetOrigin(origin + delta)
			if SERVER then
				StarCore.WalkApplied = (StarCore.WalkApplied or 0) + 1
				-- the player's physics shadow must come along, otherwise it pulls the player back
				local po = ply:GetPhysicsObject()
				if IsValid(po) then po:SetPos(origin + delta, true) end
			end
			ply.StarCoreShipSpeed = delta:Length() / engine.TickInterval()
			-- (who comes aboard moving with the ship - jumped over from a ship alongside, out of noclip at its speed - kept that
			-- speed on top of the carry and slid 120 to 320 units along the deck. On the first carried step the ship's own
			-- speed is taken off his, once; from the ground or standing still nothing changes.) (not right after a Stargate,
			-- rings or beaming: they set his speed themselves - with it he went back to 13 units in front of the gate he came out
			-- of, rcshipgates) (on a server at 100 ms
			-- it did not hold - noclip off at the ship's speed 516 off, roofdrop turn slid 91: the server does two or three of his
			-- moves in one tick, so the first carried step had the ship standing still (nothing taken off, and the chance was
			-- gone) or two ticks of its way (twice its speed, too much to be his). Waits for a step in which the ship really
			-- moved, at most half a second, and counts the ticks since his last step.)
			if ply.StarCoreWalkFresh and engine.TickCount() - (ply.StarCoreArrivedTick or -1000) > 66 then
				-- (ticks since the ship's place in "last" was taken: carryNow below takes it anew in ticks without a move of his -
				-- counted from his last move it was 2-3 ticks for one tick of the ship's way, a third of its speed)
				local gap = math.max(engine.TickCount() - (last.tick or ply.StarCoreWalkTick or 0), 1)
				local sv = delta / (engine.TickInterval() * gap)
				local s = sv:Length()
				local v = mv:GetVelocity()
				local take = s > 50 and v:Dot(sv) > s * s * 0.5
				if take then mv:SetVelocity(v - sv) end
				if StarCore.WalkFreshLog then table.insert(StarCore.WalkFreshLog, { tick = engine.TickCount(), wait = engine.TickCount() - ply.StarCoreWalkFresh, gap = gap, ship = sv, vel = v, took = take, onGround = ply:OnGround() }) end   -- (tests read this)
				ply.StarCoreWalkFresh = nil
			end
		elseif delta:LengthSqr() <= 1e-4 then ply.StarCoreShipSpeed = 0 end
	end
	-- (not after a Stargate, rings or beaming either: the half second of waiting reached past their 66 ticks, and the speed the
	-- gate gave him was taken off - back to 9 in front of the gate)
	if not (last and last.core == core and last.base == base) then ply.StarCoreWalkFresh = engine.TickCount() - (ply.StarCoreArrivedTick or -1000) > 66 and engine.TickCount() or nil
	elseif ply.StarCoreWalkFresh and engine.TickCount() - ply.StarCoreWalkFresh > 33 then ply.StarCoreWalkFresh = nil end
	ply.StarCoreWalkLast = { core = core, base = base, pos = cp, ang = ca, tick = engine.TickCount() }
	ply.StarCoreWalkEnd = not named and { core = core, pos = mv:GetOrigin(), from = mv:GetOrigin(), vel = mv:GetVelocity(), tick = engine.TickCount() } or nil
	ply.StarCoreWalkTick = engine.TickCount()
end
-- In multiplayer the player's own game runs his moves ahead of the server and does them again after every message from it
-- (and the newest one every frame). Meanwhile it has the piece he stands on where the server has it, the rest of the ship
-- where it is drawn - about a tenth of a second behind - and the picture is drawn at yet another moment. Carried there as on
-- the server, what he saw jumped by up to 70 units a frame. So there: every move is done round the piece he stands on, as it
-- is at that move; each move's end is remembered in that piece; and his view is put where that is on the ship as it is drawn.
local drawn          -- the local player's ship: core, base (the piece), yaw at the last move, his newest move
local ends = {}      -- command number % 128 -> { cn, base, pos, ang, out, lp }: where his last moves ended
-- how far from the game's own place his place on the ship may be: farther is a jump or a Stargate, the server moves people itself.
-- After his game stood still for a moment, as far more as a ship flies in that time (his place on the ship and the game's own were
-- 1000-1200 units apart then, and he saw the ship from outside for a picture; rcedgeview on a server)
local calledAt, stillTill, stillWay = 0, 0, 0
local function reach()
	local t = RealTime()
	local gap = t - calledAt
	if gap > 0.1 and gap < 1.5 then stillTill, stillWay = t + 0.6, 3500 * math.min(gap, 0.8) end
	calledAt = t
	return 600 + (t < stillTill and stillWay or 0)
end
local function offShip() drawn = nil if next(ends) then ends = {} end end
local function baseOf(ply, core)
	local named = walkBody(core)
	if named then return named end
	local g = ply:GetGroundEntity()
	if IsValid(g) and not g:IsWorld() and not g:IsPlayer() and not g:IsNPC() and g:GetMoveType() == MOVETYPE_VPHYSICS then return g end
	return drawn and drawn.core == core and IsValid(drawn.base) and drawn.base or core
end
local shipSpeed = 0   -- how fast the piece he stands on is drawn to move
-- the view turns with the ship: the piece he stands on, its yaw that is in the view angles already, and how far it is drawn to have
-- turned since - the picture gets that at once, the view angles with the next move
local turnOf, turnAt, turnBy
local function standsOn()
	if not game.SinglePlayer() then return drawn and IsValid(drawn.base) and drawn.base or nil end
	-- (single player: his own game does no moves, so there is no "drawn")
	local ply = LocalPlayer()
	if not IsValid(ply) or not cvWalk:GetBool() or not ply:Alive() or ply:InVehicle() or ply:GetMoveType() ~= MOVETYPE_WALK or ply:GetViewEntity() ~= ply then return nil end
	local core = shipOf(ply)
	return IsValid(core) and baseOf(ply, core) or nil
end
local function turnNow()
	local base = standsOn()
	local now = base and base:GetAngles().y
	if base and turnOf == base and turnAt then turnBy = math.AngleDifference(now, turnAt) else turnOf, turnAt, turnBy = base, now, nil end
end
local turned   -- what of it is in the picture already: the view's yaw without and with it, the frame
-- the ship's turn up to this very picture, read when the view is set: at PreRender the ship still lies as in the picture before. The
-- view was one or two pictures behind it, and the room shook by a few tenths of a degree in every turn; test turnview
local function turnPicture(angles)
	turnNow()
	if turnBy and angles then
		turned = { was = angles.y, now = angles.y + turnBy, frame = FrameNumber() }
		angles.y = turned.now
	else turned = nil end
end
-- and the arms with it, where the game took their angles from before that
local function turnArms(eye, oldAng, pos, ang)
	if not (turned and turned.frame == FrameNumber() and math.abs(math.AngleDifference(oldAng.y, turned.was)) < math.abs(math.AngleDifference(oldAng.y, turned.now))) then return end
	local y = math.AngleDifference(turned.now, turned.was)
	local off = pos - eye
	off:Rotate(Angle(0, y, 0))
	pos:Set(eye + off)
	oldAng.y = oldAng.y + y
	if ang ~= oldAng then ang.y = ang.y + y end
end
local onOther = -1   -- when he last stood on something else than the ship itself (a lift moves him without a key of his)
local grounded, pressed = -1, -1   -- when he last had the deck under his feet, a key for a step or a jump
local lastCn, chained   -- the newest move so far; the move done before in this go
local devSince, devSeen   -- since when, and when last, the server had him somewhere else on the ship than his own game
local function carryDrawn(ply, mv, cmd)
	if not cvWalk:GetBool() or ply:InVehicle() or ply:GetMoveType() ~= MOVETYPE_WALK then
		if StarCore.WalkTrace and drawn then StarCore.WalkTrace(cmd:CommandNumber(), "off: seat / move type") end
		offShip() return
	end
	local core = shipOf(ply)
	if not IsValid(core) then
		if StarCore.WalkTrace and drawn then StarCore.WalkTrace(cmd:CommandNumber(), "off: no ship") end
		offShip() return
	end
	if drawn and drawn.core ~= core then
		if StarCore.WalkTrace then StarCore.WalkTrace(cmd:CommandNumber(), "ship found anew: " .. core:GetClass()) end
		offShip()
	end
	local base = baseOf(ply, core)
	local origin = mv:GetOrigin()
	local cn = cmd:CommandNumber()
	-- his own game's move before, or the server's place (the nearer one of where that move ended and the same spot of the ship
	-- as the server has it)
	local from = base
	local fp, fa = base:GetNetworkOrigin(), base:GetNetworkAngles()
	local e = ends[(cn - 1) % 128]
	if e and e.cn == cn - 1 and e.out and IsValid(e.base) then
		-- (a message from the server: the game goes back to what that says and does the moves since once more - the first of them
		-- starts at the server's place. The one after the last, and the newest over again every frame, start at his own move's end.
		-- By which of the two is nearer alone, a lift - the server moves him, his game does not know - was taken for the own move
		-- now and then, and the view jumped the 90 units the ship is ahead; deckflight)
		-- (but the game may go on from a move of its own after a message too, and it may have pushed him a little after the
		-- move - in a climb: by the order alone, the view jumped the 50 units the ship is ahead; sgshake. Clearly nearer counts)
		local own = origin:DistToSqr(e.out)
		local there = origin:DistToSqr(LocalToWorld(e.lp, angle_zero, e.base:GetNetworkOrigin(), e.base:GetNetworkAngles()))
		local again = lastCn and cn < lastCn and chained ~= cn - 1
		-- (who stands still on the ship itself: the nearer of the two, as before - by the order the view jumped now and then in a
		-- climb and a turn; sgshake)
		local ge = ply:GetGroundEntity()
		if IsValid(ge) and ge ~= base then onOther = RealTime() end
		local still = RealTime() - onOther > 0.5 and cmd:GetForwardMove() == 0 and cmd:GetSideMove() == 0 and not cmd:KeyDown(IN_JUMP) and ply:OnGround()
		if still then again = false end
		if own < 0.25 or not again and own <= there or again and own < 16 * 16 and own * 16 < there or not still and lastCn and cn <= lastCn and chained == cn - 1 and own < 60 * 60 then
			from, fp, fa = e.base, e.pos, e.ang
		end
		-- (for a test only: which of the two was taken, and why - nil in play)
		if StarCore.WalkTrace then StarCore.WalkTrace(cn, again, still, math.sqrt(own), math.sqrt(there), from == e.base, base, e.base, lastCn, chained) end
	end
	lastCn, chained = math.max(lastCn or 0, cn), cn
	local np = LocalToWorld((WorldToLocal(origin, angle_zero, fp, fa)), angle_zero, from:GetPos(), from:GetAngles())
	-- (a message in which the ship has moved and he not yet - a tick without a move of his - puts him back by a tick's way, 12
	-- units, till the next one: a jump of the picture, sgshake and rcview on a server. Believed only if it lasts)
	-- (who stands still on a ship that moves: for a walk or a jump the server is right at once)
	-- (in a climb the deck is out from under the feet for a few moves, and the game lets him fall: still standing. Who really
	-- falls does so for longer than 0.15 s)
	local v = mv:GetVelocity()
	if ply:OnGround() then grounded = RealTime() end
	if cmd:GetForwardMove() ~= 0 or cmd:GetSideMove() ~= 0 or cmd:KeyDown(IN_JUMP) then pressed = RealTime() end
	-- (not by his speed: for a move now and then he has the ship's own, 300-400 a second, from the server - the view's jump
	-- is just that move. Nothing pressed for 0.3 s: he has slid to a stop as well)
	local stands = RealTime() - onOther > 0.5 and RealTime() - pressed > 0.3 and RealTime() - grounded < 0.15
	if stands and v.x * v.x + v.y * v.y < 5 * 5 and (math.abs(v.z) < 5 or not ply:OnGround()) and shipSpeed > 50 and e and e.cn == cn - 1 and e.lp and IsValid(e.base) then
		local own = LocalToWorld(e.lp, angle_zero, e.base:GetPos(), e.base:GetAngles())
		local d, t = np:DistToSqr(own), RealTime()
		if d > 0.1 and d < 60 * 60 then
			devSince, devSeen = devSince or t, t
			if t - devSince < 0.25 then np = own end
		elseif not devSeen or t - devSeen > 0.1 then devSince = nil end
	end
	-- (farther: a jump or a Stargate, the server moves people itself)
	local ok = np:DistToSqr(origin) < reach() ^ 2
	if ok then mv:SetOrigin(np) end
	local yaw = core:GetAngles().y
	local m = { cn = cn, base = base, pos = base:GetPos(), ang = base:GetAngles(), stands = stands }
	-- (a move done again keeps the time it was first done: the view is drawn between the last two moves by that time. Kept only
	-- when the move before was the same one, it began anew in every go after a message from the server - the newest move is never
	-- the one before it there - and on a server the view stepped back a tick's way and on again with every message, walking on a
	-- still SpaceGrid hull: 7 units, 30-63 frames in 2 s; rcview)
	local before = ends[cn % 128]
	if before and before.cn == cn and before.at then m.at = before.at
	elseif drawn and drawn.move and drawn.move.cn == cn then m.at = drawn.move.at else m.at = RealTime() end
	ends[cn % 128] = m
	drawn = { core = core, base = base, yaw = yaw, move = m }
end
local function carried(ply, mv)
	local m = drawn and drawn.move
	if not m then return end
	m.out = mv:GetOrigin()
	m.speed = mv:GetVelocity():Length()
	m.lp = WorldToLocal(m.out, angle_zero, m.pos, m.ang)
end
-- where he is on the ship as it is drawn now: between his last two moves, as the game draws any player. A correction from the
-- server (with lag, walking on a flying deck) is worn off in a moment instead of seen as a jump - in the ship, not in the world
-- (kept for a frame is the place in the ship only: the game asks at several moments of it, with the ship at other places)
local shown = {}   -- frame, base, lp (as it is), off (what is still worn off), t
local function drawnPlace()
	local m = drawn and drawn.move
	if not (m and m.lp and IsValid(m.base)) then shown = {} return end
	if shown.frame == FrameNumber() and shown.base == m.base then return LocalToWorld(shown.lp + shown.off, angle_zero, m.base:GetPos(), m.base:GetAngles()) end
	local lp = m.lp
	local e = ends[(m.cn - 1) % 128]
	if e and e.cn == m.cn - 1 and e.lp and IsValid(e.base) then
		local was = e.base == m.base and e.lp or WorldToLocal(LocalToWorld(e.lp, angle_zero, e.base:GetPos(), e.base:GetAngles()), angle_zero, m.base:GetPos(), m.base:GetAngles())
		if was:DistToSqr(lp) < 64 * 64 then lp = LerpVector(math.Clamp((RealTime() - m.at) / engine.TickInterval(), 0, 1), was, lp) end
	end
	local now, off = RealTime(), vector_origin
	if shown.base == m.base and now - shown.t < 0.5 then
		local dt = now - shown.t
		off = shown.off * math.exp(-dt / 0.1)
		local jump = shown.lp - lp
		local far = jump:Length()
		-- (farther than his own speed takes him: a correction. Whoever stands still takes no steps at all. Measured by one speed for
		-- all, 600 a second and 2 more, corrections of 2 to 6 units a frame were seen as jumps of the view, standing and walking;
		-- server at 100 ms. A lift moves him without a speed of his: there as before)
		local own = m.stands and 0.3 or RealTime() - onOther > 0.5 and (100 + 1.3 * (m.speed or 0)) * dt + 0.5 or 600 * dt + 2
		if far > own and far < 128 then off = off + jump end
		if off:LengthSqr() > 128 * 128 then off = vector_origin end
	end
	shown = { frame = FrameNumber(), base = m.base, lp = lp, off = off, t = now }
	return LocalToWorld(lp + off, angle_zero, m.base:GetPos(), m.base:GetAngles())
end

-- out of a Stargate on board of a flying ship (Ascension Gates): on the ship from that moment - before, it flew 24 units on under
-- the feet first, and whoever came out stood in the horizon (server)
if SERVER then
	hook.Add("StarGate.Arrived", "StarCore.Walk", function(ply)
		if not ply:IsPlayer() then return end
		ply.StarCoreArrivedTick = engine.TickCount()
		if not cvWalk:GetBool() then return end
		ply.StarCoreWalkCheck, ply.StarCoreWalkSpot = 0, ply:GetPos()
		local core = shipOf(ply)
		local base = IsValid(core) and (walkBody(core) or core)
		ply.StarCoreWalkLast = base and { core = core, base = base, pos = base:GetPos(), ang = base:GetAngles() } or nil
		ply.StarCoreWalkEnd, ply.StarCoreEnd = nil, nil
		ply.StarCoreWalkTick = engine.TickCount()
	end)
	-- (not by a part of one's own ship: a seat or a crate touches whoever walks there in flight, and taken for a hit from outside
	-- they were let go for that moment and slid up to 96 units - propseat on a server)
	hook.Add("EntityTakeDamage", "StarCore.WalkHit", function(e, d)
		if e:IsPlayer() and not (StarCore.OwnBlow and StarCore.OwnBlow(e, d)) then e.StarCoreHit = engine.TickCount() end
	end)
	-- the same on a deck of props: the game's physics drags him along only in part - with lag, in boost, he slid up to 70 units back
	-- on the deck in the ticks without a move of his, and was put right with the next one; propseat on a server. From where his last
	-- move ended on the ship
	local function carryProps(ply, tick)
		local last, at = ply.StarCoreWalkLast, ply.StarCoreWalkEnd
		if not (last and at and at.core == last.core and last.base == last.core and ply.StarCoreWalkTick and ply.StarCoreWalkTick ~= tick and tick - ply.StarCoreWalkTick < 200 and cvWalk:GetBool()
			and ply:Alive() and not ply:InVehicle() and ply:GetMoveType() == MOVETYPE_WALK and IsValid(last.core) and ply.StarCoreWalkCore == last.core and not walkBody(last.core)) then return end
		local core, g = last.core, ply:GetGroundEntity()
		if not (g == NULL or IsValid(g) and (g == core or StarCore.PartCore and StarCore.PartCore[g] == core)) then return end
		if core:GetVelocity():LengthSqr() < 100 * 100 or (ply.StarCoreHit or 0) >= at.tick or (ply.SGLifted or 0) >= at.tick then return end
		local origin, cp, ca = ply:GetPos(), core:GetPos(), core:GetAngles()
		local far = 48 + cp:Distance(last.pos)
		if origin:DistToSqr(at.pos) > far * far and not putBack(at, origin) then return end   -- (a jump, a Stargate)
		local np = LocalToWorld((WorldToLocal(at.pos, angle_zero, last.pos, last.ang)), angle_zero, cp, ca)
		if origin.z > np.z then np.z = math.min(origin.z, np.z + 2) end   -- (the deck lifts his feet out of it)
		if np:DistToSqr(origin) > 1e-4 then
			ply:SetLocalPos(np)
			local po = ply:GetPhysicsObject()
			if IsValid(po) then po:SetPos(np, true) end
			ply.StarCoreWalkSpot = np
		end
		at.pos = np
		last.pos, last.ang, last.tick = cp, ca, tick
	end
	-- who has just come aboard - put there, beamed, out of noclip - and has had no move there yet: of the ship from now on. Known only
	-- from his first move on, with his game standing still for a moment then, a climbing hall's floor went up through him and he fell
	-- out: 10 of 16 on a server
	local function takeAboard(ply, tick)
		if not cvWalk:GetBool() or not ply:Alive() or ply:InVehicle() or ply:GetMoveType() ~= MOVETYPE_WALK then return end
		local core = shipOf(ply)
		local base = IsValid(core) and walkBody(core)
		if not base then return end
		ply.StarCoreWalkLast = { core = core, base = base, pos = base:GetPos(), ang = base:GetAngles(), tick = tick }
		ply.StarCoreWalkFresh = tick - (ply.StarCoreArrivedTick or -1000) > 66 and tick or nil   -- (the ship's own speed is taken off his, as at a first move)
		-- (and his spot on it: the game puts him back to where he came in, tick for tick, until he moves)
		local at = ply:GetPos()
		ply.StarCoreWalkTick, ply.StarCoreEnd = tick, { core = core, vel = ply:GetVelocity(), pos = at, from = at, old = ply.StarCoreMoveEnd, tick = tick }
	end
	-- who had no move yet in this tick, along with the ship as far as it is now
	local function carryNow(ply, tick)
		local last = ply.StarCoreWalkLast
		if not last then return takeAboard(ply, tick) end
		if last and IsValid(last.core) and not walkBody(last.core) then return carryProps(ply, tick) end
		if not (last and ply.StarCoreWalkTick and ply.StarCoreWalkTick ~= tick and tick - ply.StarCoreWalkTick < 200 and cvWalk:GetBool() and ply:Alive() and not ply:InVehicle() and ply:GetMoveType() == MOVETYPE_WALK
			and IsValid(last.core) and IsValid(last.base) and ply.StarCoreWalkCore == last.core and walkBody(last.core) == last.base) then return end
		local origin, cp, ca = ply:GetPos(), last.base:GetPos(), last.base:GetAngles()
		-- (without a move for a few ticks, in a turn, the game's physics puts the player back to where they were a tick before - 13
		-- units at 800 a second, and each such tick was carried on from there: whoever stood still slid up to 280 units along the
		-- deck; server at 100 ms. Taken back as before a move: not what came with a hit or from a lift)
		local at, was, back = origin, ply.StarCoreEnd, false
		if was and was.core == last.core and (ply.StarCoreHit or 0) < was.tick and (ply.SGLifted or 0) < was.tick
			and (cp:DistToSqr(last.pos) > 0.0025 or ca ~= last.ang or last.base:GetUp().z < 0.9999) then
			local g, far = ply:GetGroundEntity(), 48 + cp:Distance(last.pos)
			if (g == last.base or not IsValid(g)) and (origin:DistToSqr(was.pos) < far * far or putBack(was, origin)) then at, back = was.pos, true end
		end
		local np = LocalToWorld((WorldToLocal(at, angle_zero, last.pos, last.ang)), angle_zero, cp, ca)
		local d = np:DistToSqr(origin)
		-- (jumped in this very tick: not by the ship left behind - rcshipgates, server)
		if jumpedOff(ply, origin) then
			ply.StarCoreWalkLast, ply.StarCoreWalkCheck, ply.StarCoreEnd = nil, 0, nil
			return takeAboard(ply, tick)
		end
		if d > 1e-4 and (d < 300 * 300 or back) then
			-- (SetLocalPos: SetPos is a teleport for the game - the smoothing of the view starts anew, a jump came down 190 units off)
			ply:SetLocalPos(np)
			local po = ply:GetPhysicsObject()
			if IsValid(po) then po:SetPos(np, true) end
			ply.StarCoreWalkSpot = np
			if ply.StarCoreEnd then ply.StarCoreEnd.pos, ply.StarCoreEnd.filled = np, true end
		end
		last.pos, last.ang, last.tick = cp, ca, tick
	end
	-- A shot at somebody on the same flying ship (at 100 ms 0 of 13 hit in boost and in a climb): for a shot the server takes the
	-- other players back to where they were in the world, the ship and who shoots from it not. On one ship they are where
	-- they are on it - the rest as ever. (asked for
	-- by AGP's shot checks as well: a body asked for before - is a gate, a shield in the way? - is kept for a tenth of a second
	-- where the server had taken it back to; so before they ask)
	function StarCore.ShotAboard(e)
		if game.SinglePlayer() or not IsValid(e) then return end
		local ply = e:IsPlayer() and e or (IsValid(e:GetOwner()) and e:GetOwner():IsPlayer() and e:GetOwner())
		if not ply or ply:InVehicle() or not cvWalk:GetBool() then return end
		local core = ply.StarCoreWalkCore
		if not IsValid(core) or not ply.StarCoreWalkLast then return end
		local base = walkBody(core) or core
		if base:GetVelocity():LengthSqr() < 50 * 50 and (not ply.StarCoreShipSpeed or ply.StarCoreShipSpeed < 50) then return end
		ply:LagCompensation(false)
		-- (the others aboard: as far as the ship is now)
		for _, o in ipairs(player.GetAll()) do
			if o ~= ply and o.StarCoreWalkCore == core then
				carryNow(o, engine.TickCount())
			end
		end
		local tr = util.TraceLine({ start = ply:GetShootPos(), endpos = ply:GetShootPos() + ply:GetAimVector() * 8192, mask = MASK_SHOT, filter = ply })
		local hit = tr.Entity
		local aboard = IsValid(hit) and (hit == base or hit == core or hit:IsPlayer() and hit.StarCoreWalkCore == core or StarCore.PartCore[hit] == core)
		if not aboard then ply:LagCompensation(true) end
	end
	hook.Add("EntityFireBullets", "StarCore.Walk", function(e) StarCore.ShotAboard(e) end)
	-- A tick without a move of his (a lagging connection, seen at 100 ms): the ship flew on without him until the next one, 12
	-- units a tick - whoever stood near a wall was pushed out through it by two such ticks (deckflight, server), or into a gate's
	-- horizon behind him
	hook.Add("Think", "StarCore.Walk", function()
		local tick = engine.TickCount()
		for _, ply in ipairs(player.GetAll()) do carryNow(ply, tick) end
	end)
end

if CLIENT and not game.SinglePlayer() then
	hook.Add("SetupMove", "StarCore.Walk", function(ply, mv, cmd) if ply == LocalPlayer() then carryDrawn(ply, mv, cmd) end end)
	hook.Add("FinishMove", "StarCore.Walk", function(ply, mv) if ply == LocalPlayer() then carried(ply, mv) end end)
	hook.Add("CalcView", "StarCore.Walk", function(ply, origin, angles)
		if not drawn or ply ~= LocalPlayer() or not ply:Alive() or ply:GetViewEntity() ~= ply then return end
		turnPicture(angles)
		local at = drawnPlace()
		if not at then return end
		local eye = at + ply:GetCurrentViewOffset()
		if eye:DistToSqr(origin) < reach() ^ 2 then origin:Set(eye) end
	end)
	-- (the arms: the game puts them round its own place for the eyes)
	hook.Add("CalcViewModelView", "StarCore.Walk", function(_, _, oldPos, oldAng, pos, ang)
		local ply = LocalPlayer()
		if not drawn or not ply:Alive() or ply:GetViewEntity() ~= ply then return end
		local at = drawnPlace()
		if not at then return end
		local d = at + ply:GetCurrentViewOffset() - oldPos
		if d:LengthSqr() > reach() ^ 2 then return end
		oldPos:Add(d)
		if pos ~= oldPos then pos:Add(d) end
		turnArms(at + ply:GetCurrentViewOffset(), oldAng, pos, ang)
	end)
	-- (his own body, seen in a mirror or from outside)
	hook.Add("PrePlayerDraw", "StarCore.Walk", function(ply)
		if not drawn or ply ~= LocalPlayer() then return end
		local at = drawnPlace()
		if at then ply:SetRenderOrigin(at) ply.StarCoreDrawnAt = true end
	end)
	hook.Add("PostPlayerDraw", "StarCore.Walk", function(ply)
		if ply.StarCoreDrawnAt then ply.StarCoreDrawnAt = nil ply:SetRenderOrigin(nil) end
	end)
	-- The others aboard: the game draws them and the ship at two moments - in full flight 80 units further back on the deck than they
	-- stand, in a climb half in it (server). Both as the server sent them last gives their place on the ship; there they are drawn,
	-- on the ship as it is drawn. Their own steps are worn in over a tenth of a second.
	local others, cores, nextLook = {}, {}, 0
	hook.Add("PreRender", "StarCore.Walk", function()
		local now = RealTime()
		if now > nextLook then nextLook = now + 0.25 cores = ents.FindByClass("starcore") end
		for _, ply in ipairs(player.GetAll()) do
			local st, at = others[ply], nil
			if #cores > 0 and cvWalk:GetBool() and ply ~= LocalPlayer() and ply:Alive() and not ply:IsDormant() and not ply:InVehicle() and ply:GetMoveType() == MOVETYPE_WALK then
				for _, core in ipairs(cores) do
					if IsValid(core) and not core:IsDormant() and core:GetNWBool("starcore_hover") then
						local base = walkBody(core) or core
						local lp = WorldToLocal(ply:GetNetworkOrigin(), angle_zero, base:GetNetworkOrigin(), base:GetNetworkAngles())
						-- (in the body one walks in, by its own box: the core on it is drawn at yet another moment - in a climb they were
						-- aboard one frame and not the next)
						local mn, mx = base:OBBMins(), base:OBBMaxs()
						local aboard = base ~= core and lp.x > mn.x - 16 and lp.x < mx.x + 16 and lp.y > mn.y - 16 and lp.y < mx.y + 16 and lp.z > mn.z - 16 and lp.z < mx.z + 96
						if aboard or base == core and inside(core, base:LocalToWorld(lp)) then
							if not st or st.base ~= base or st.to:DistToSqr(lp) > 200 * 200 then st = { base = base, from = lp, to = lp, t = now }
							elseif st.to ~= lp then
								st.from = LerpVector(math.Clamp((now - st.t) / 0.1, 0, 1), st.from, st.to)
								st.to, st.t = lp, now
							end
							others[ply] = st
							at = base:LocalToWorld(LerpVector(math.Clamp((now - st.t) / 0.1, 0, 1), st.from, st.to))
							break
						end
					end
				end
			end
			-- (a player is drawn where they are, whatever SetRenderOrigin says: put there; the game sets its own place again next frame)
			if at then
				ply:SetPos(at)
				ply:InvalidateBoneCache()
			elseif st then others[ply] = nil end
		end
	end)
else
	-- does he stand right beside a piece of the ship he walks on - a seat, a crate, a wall? (the deck under him does not count) His body
	-- caught on it now and then, in boost, and the ship swung 5 degrees off its course, propcrate
	local out = Vector()
	local function besidePart(ply, at, core, fast)
		local far = math.Clamp(fast * engine.TickInterval(), 6, 32)
		out.x, out.y = far, far
		local mins, maxs = ply:GetHull()
		if ply:Crouching() then mins, maxs = ply:GetHullDuck() end
		local from, g = at + Vector(0, 0, 4), ply:GetGroundEntity()
		local tr = util.TraceHull({ start = from, endpos = from, mins = mins - out, maxs = maxs + out, mask = MASK_SOLID, ignoreworld = true,
			filter = function(e) return e ~= ply and e ~= g and (e == core or StarCore.PartCore and StarCore.PartCore[e] == core) or false end })
		return tr.Hit
	end
	hook.Add("SetupMove", "StarCore.Walk", function(ply, mv) carry(ply, mv, true) end)
	hook.Add("FinishMove", "StarCore.Walk", function(ply, mv)
		carry(ply, mv, false)
		ply.StarCoreMoveEnd = mv:GetOrigin()
		local last = ply.StarCoreWalkLast
		-- (a ship of props in flight: the body of whoever is off the deck - a jump, a step up a seat - stands still for the game's physics,
		-- since we carry him, and the ship's seat or wall ran into it at full speed: the ship was thrown round by it, he was thrown off.
		-- As long as he is in the air or right beside a piece of it his body meets nothing; his own steps and falls still do.)
		if SERVER then
			local po = ply:GetPhysicsObject()
			if ply.StarCoreAirBody and ply.StarCoreAirBody ~= po then ply.StarCoreAirBody = nil end
			local fast = last and not walkBody(last.core) and ply:Alive() and last.core:GetVelocity():Length() or 0
			local air = fast > 100 and (ply:GetGroundEntity() == NULL or besidePart(ply, mv:GetOrigin(), last.core, fast))
			if IsValid(po) and (air or false) ~= (ply.StarCoreAirBody ~= nil) then
				po:EnableCollisions(not air)
				ply.StarCoreAirBody = air and po or nil
			end
		end
		if last and walkBody(last.core) == last.base then ply.StarCoreEnd = { core = last.core, vel = mv:GetVelocity(), pos = mv:GetOrigin(), from = mv:GetOrigin(), tick = engine.TickCount() } else ply.StarCoreEnd = nil end
	end)
end

if CLIENT then
	--
	--
	--
	if not game.SinglePlayer() then
		local shipAt, shipT, shipWas
		hook.Add("PreRender", "StarCore.WalkTurn", function()
			local base = drawn and IsValid(drawn.base) and drawn.base or nil
			local t = RealTime()
			turnNow()
			if base and shipWas == base and shipAt and t > shipT then shipSpeed = base:GetPos():Distance(shipAt) / (t - shipT) elseif not base then shipSpeed = 0 end
			shipAt, shipT, shipWas = base and base:GetPos(), t, base
		end)
	else
		-- (single player: the server's count of the turn never came here - the view stood still in the world while the ship turned)
		hook.Add("CalcView", "StarCore.Walk", function(ply, _, angles) if ply == LocalPlayer() then turnPicture(angles) end end)
		hook.Add("CalcViewModelView", "StarCore.Walk", function(_, _, _, oldAng, pos, ang) turnArms(LocalPlayer():EyePos(), oldAng, pos, ang) end)
	end
	hook.Add("CreateMove", "StarCore.WalkTurn", function(cmd)
		local y = turnBy
		turnBy = nil
		if y and turnAt then turnAt = math.NormalizeAngle(turnAt + y) end
		if not y or y == 0 then return end
		local a = cmd:GetViewAngles()
		a.y = a.y + y
		cmd:SetViewAngles(a)
	end)
end
