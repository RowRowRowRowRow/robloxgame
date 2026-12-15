--!strict
-- Server only. Use a unique UPPERCASE key per promotion (never recycle a key).
-- Optional expiresAt is the first invalid UTC Unix second. Leave retired entries
-- here with an expiry so players can distinguish expired codes from typos.
return {
	CORESTART = { coins = 25, xp = 30 },
} :: { [string]: { coins: number, xp: number, expiresAt: number? } }
