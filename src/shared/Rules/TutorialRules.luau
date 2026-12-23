--!strict
-- The tutorial's order and what each step lets you press (server/Tutorial runs it, client/Tutorial draws it). Pure:
-- time comes in.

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

-- Two Creator Hub funnels. Roblox files steps by number: a new one goes at the end, or the charts must start at the day
-- it was published.
-- Onboarding: a new player's first session, from joining to coming back for a second match, tutorial or not.
TutorialRules.JOINED = "Joined"
TutorialRules.FIRST_MATCH = "First match started"
TutorialRules.MATCH_DONE = "First match finished"
TutorialRules.SECOND_MATCH = "Second match started"
TutorialRules.FUNNEL = { TutorialRules.JOINED, TutorialRules.FIRST_MATCH, TutorialRules.MATCH_DONE, TutorialRules.SECOND_MATCH }
-- The tutorial: shown the popup, said yes, then every step.
TutorialRules.OFFERED = "Popup shown"
TutorialRules.ACCEPTED = "Said yes"
TutorialRules.LESSON_FUNNEL = { TutorialRules.OFFERED, TutorialRules.ACCEPTED }
for _, step in TutorialRules.STEPS do
	table.insert(TutorialRules.LESSON_FUNNEL, step)
end

-- The number of step `name` in `funnel` for someone who has reached number `reached` (0: none), or nil if it isn't
-- their next one. Roblox counts every step before a logged one as done, so none may be skipped: a returning player's
-- match must not count.
function TutorialRules.funnelStep(funnel: { string }, reached: number, name: string): number?
	return if funnel[reached + 1] == name then reached + 1 else nil
end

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
