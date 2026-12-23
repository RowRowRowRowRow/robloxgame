--!strict
-- The first-join tutorial's order and what each step lets you press (server/Tutorial runs it, client/Tutorial draws
-- it). Pure: time comes in.

local TutorialRules = {}

export type Progress = { index: number, startedAt: number, stepAt: number }

-- One thing at a time, in this order. After the last comes "done": the celebration before the lobby.
TutorialRules.STEPS = { "walk", "jump", "slide", "swing", "parry", "dash", "grab", "bash", "score" }
TutorialRules.DONE = "done"

-- The one action each step is about. Every other action is locked meanwhile, so a wrong press can't spoil it.
-- (A bash is the swing button while you carry the bomb.)
TutorialRules.ACTION = { slide = "Skid", swing = "Swing", parry = "Parry", dash = "Dash", bash = "Swing" } :: { [string]: string }

-- These wait until they are sure to work: the enemy's hammer is held in the air, or the enemy is in reach.
local WAITS: { [string]: boolean } = { parry = true, dash = true, bash = true }

-- step: where to start (nil or unknown: at the beginning).
function TutorialRules.new(t: number, step: string?): Progress
	return { index = if step then table.find(TutorialRules.STEPS, step) or 1 else 1, startedAt = t, stepAt = t }
end

function TutorialRules.step(p: Progress): string
	return TutorialRules.STEPS[p.index] or TutorialRules.DONE
end

-- The current step is done: on to the next. False once everything is.
function TutorialRules.advance(p: Progress, t: number): boolean
	if p.index > #TutorialRules.STEPS then
		return false
	end
	p.index += 1
	p.stepAt = t
	return true
end

-- Where someone whose body was lost at `step` starts again. The bomb is gone with it, so fetch it first.
function TutorialRules.resume(step: string): string
	return if step == "bash" or step == "score" then "grab" else step
end

-- May `action` ("Swing", "Parry", "Dash", "Skid") be used during `step`? ready: it is sure to work right now.
function TutorialRules.allows(step: string, action: string, ready: boolean): boolean
	return TutorialRules.ACTION[step] == action and (ready or not WAITS[step])
end

-- Out of time: `maxTime` in all, but never while they are getting on (a step finished within `stuck` seconds).
function TutorialRules.expired(p: Progress, t: number, maxTime: number, stuck: number): boolean
	return t - p.startedAt >= maxTime and t - p.stepAt >= stuck
end

return TutorialRules
