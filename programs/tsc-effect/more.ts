import { Effect } from "effect";

// The type lists what can go wrong.
const bake = (guests: number): Effect.Effect<string, "no flour"> =>
  guests > 10 ? Effect.fail("no flour") : Effect.succeed(`Cake for ${guests}`);

// This type says that nothing can, because the failure is handled.
const party: Effect.Effect<string> = bake(12).pipe(
  Effect.catch(() => Effect.succeed("Toast for everybody")),
);

Effect.runPromise(party).then(console.log);
