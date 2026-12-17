--!strict
-- Shared type definitions. Types that cross the client/server boundary live
-- here so both sides agree.

export type Gear = {
	wind: boolean,
	breach: boolean,
}

export type Finisher = "Shatter" | "Lightning" | "Firework" | "Ghost"

return nil
