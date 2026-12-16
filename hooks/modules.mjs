import { register as tokenWeather } from "./token-weather.mjs";
import { register as typed } from "./st-typed.mjs";

export function register(on) {
  tokenWeather(on);
  typed(on);
}
