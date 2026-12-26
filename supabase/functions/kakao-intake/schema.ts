// AI가 돌려줄 모양. 글자 칸은 없으면 "", 숫자 칸은 없으면 null (금액=만원, 면적=평)
import { z } from "npm:zod@4.6.7";

export const IntakeSchema = z.object({
  client_name: z.string(),
  phone: z.string(),
  other_contacts: z.string(),
  company: z.string(),
  property_type: z.enum(["사무실", "상가", "주거", "매매"]),
  region: z.string(),
  area_min_pyeong: z.number().nullable(),
  area_max_pyeong: z.number().nullable(),
  deposit_max_manwon: z.number().int().nullable(),
  rent_max_manwon: z.number().int().nullable(),
  move_in: z.string(),
  received_date: z.string(),
  meeting: z.object({ date: z.string(), time: z.string(), note: z.string() }).nullable(),
  inquired_listings: z.array(
    z.object({ listing_no: z.string(), location: z.string(), floor: z.string(), note: z.string() }),
  ),
  memo: z.string(),
  uncertain: z.array(
    z.enum(["client_name", "phone", "company", "property_type", "region", "area", "deposit", "rent", "move_in", "memo", "meeting"]),
  ),
});
