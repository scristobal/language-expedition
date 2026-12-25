const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

async function boil(what, ms) {
  await sleep(ms);
  console.log(`${what} is ready`);
}

console.log("Start");
await Promise.all([boil("Tea", 900), boil("Egg", 300)]);
console.log("Breakfast!");
