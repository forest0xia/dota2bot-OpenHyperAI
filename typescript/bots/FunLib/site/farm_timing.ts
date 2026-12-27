import { farmTimingPart1 } from "./farm_timing_part1";
import { farmTimingPart2 } from "./farm_timing_part2";
import { farmTimingPart3 } from "./farm_timing_part3";

export const ConsiderIsTimeToFarm: { [key: string]: () => boolean } = Object.assign(
    {},
    farmTimingPart1,
    farmTimingPart2,
    farmTimingPart3
);
