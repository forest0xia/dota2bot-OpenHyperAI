import * as jmz from "bots/FunLib/jmz_func";
import { Lane, Unit, Vector } from "bots/ts_libs/dota";

export const nextMovementTimeByBot: Record<string, number> = {};

export function getSafeHeightLevel(loc: Vector): number | null {
    if (typeof GetHeightLevel === "function") {
        const h = GetHeightLevel(loc);
        if (typeof h === "number") return h;
    }
    return null;
}

/**
 * Step `dist` units back toward our Ancient STRICTLY along the lane road spline
 * (`GetAmountAlongLane` + `GetLocationAlongLane`), climbing out of low-ground river/stream
 * dips (e.g. Dire Top T2 river hollow around (-1750, 5600)) onto adjacent level/high road!
 */
export function stepBackAlongLane(
    lane: Lane,
    anchorLoc: Vector,
    dist: number,
    ourAncLoc: Vector,
    minDistFromUnit?: Unit | null,
    allowForwardClimb?: boolean,
    avoidLowGround?: boolean
): Vector {
    const info = GetAmountAlongLane(lane, anchorLoc);
    if (info && info.amount != null) {
        const laneTotalLen = lane === Lane.Mid ? 14000 : 18500;
        let amt = Math.max(0.08, info.amount - dist / laneTotalLen);
        const stepAmt = dist <= 450 ? 0.008 : 0.018;
        let baseCand: Vector | null = null;
        let baseAmt = amt;
        let bestPassable: Vector | null = null;
        for (let i = 0; i < 8; i++) {
            const cand = GetLocationAlongLane(lane, amt);
            if (IsLocationPassable(cand)) {
                bestPassable = cand;
                const dAnchor = jmz.GetDistance(cand, anchorLoc);
                const dUnitOk =
                    !minDistFromUnit ||
                    GetUnitToLocationDistance(minDistFromUnit, cand) >= dist - 80;
                if (dAnchor >= dist - 80 && dUnitOk) {
                    baseCand = cand;
                    baseAmt = amt;
                    break;
                }
            }
            amt = Math.max(0.08, amt - stepAmt);
            if (amt <= 0.08) break;
        }
        const chosen = baseCand !== null ? baseCand : bestPassable;
        if (chosen !== null) {
            if (avoidLowGround) {
                const baseH = getSafeHeightLevel(chosen);
                if (baseH !== null) {
                    const safeUnitDist = minDistFromUnit ? Math.max(920, dist - 140) : 0;
                    const isSafeHigher = (alt: Vector): boolean => {
                        if (!IsLocationPassable(alt)) return false;
                        const altH = getSafeHeightLevel(alt);
                        if (altH === null || altH <= baseH) return false;
                        if (minDistFromUnit && GetUnitToLocationDistance(minDistFromUnit, alt) < safeUnitDist) {
                            return false;
                        }
                        return true;
                    };

                    const orderedOffsets: number[] = [];
                    if (allowForwardClimb) {
                        orderedOffsets.push(0.018, 0.032, 0.046);
                    }
                    orderedOffsets.push(-0.02, -0.035, -0.052, -0.07);

                    for (const delta of orderedOffsets) {
                        const probeAmt = Clamp(baseAmt + delta, 0.08, 0.94);
                        const alt = GetLocationAlongLane(lane, probeAmt);
                        if (isSafeHigher(alt)) {
                            return alt;
                        }
                    }

                    // If still in a low-ground river/stream hollow (height <= 2, e.g. Dire Top T2 dip (-1750, 5600)),
                    // probe nearby upper-road shoulders while staying strictly within 320u of the lane centerline!
                    if (baseH <= 2) {
                        const lateralProbes: Vector[] = [];
                        if (lane === Lane.Top) {
                            if (allowForwardClimb) {
                                lateralProbes.push(Vector(chosen.x + 560, chosen.y + 320, chosen.z));
                            }
                            lateralProbes.push(
                                Vector(chosen.x - 540, chosen.y + 280, chosen.z),
                                Vector(chosen.x, chosen.y + 320, chosen.z)
                            );
                        } else if (lane === Lane.Bot) {
                            if (allowForwardClimb) {
                                lateralProbes.push(Vector(chosen.x + 320, chosen.y + 540, chosen.z));
                            }
                            lateralProbes.push(Vector(chosen.x - 300, chosen.y - 520, chosen.z));
                        }
                        for (const alt of lateralProbes) {
                            const altLane = GetAmountAlongLane(lane, alt);
                            if (altLane && altLane.distance <= 320 && isSafeHigher(alt)) {
                                return alt;
                            }
                        }
                    }
                }
            }
            return chosen;
        }
    }
    const fallback = jmz.VectorTowards(anchorLoc, ourAncLoc, dist);
    return IsLocationPassable(fallback) ? fallback : anchorLoc;
}
