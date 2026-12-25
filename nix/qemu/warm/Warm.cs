using System;
using System.IO;
using System.Reflection;
using System.Threading.Tasks;

// Keeps Dafny loaded, like Warm.java does for compilers on the JVM.
//   Warm.dll <Dafny.dll> [fixed arguments]
static class Warm {
  static async Task Main(string[] a) {
    var answers = Console.Out;
    var entry = Assembly.LoadFrom(a[0]).EntryPoint!;
    while (Console.In.ReadLine() is { } line) {
      // <file>, or <file>|<arguments instead of the fixed ones>
      var parts = line.Split('|');
      var before = parts.Length > 1 ? parts[1].Split(' ') : a[1..];
      string[] arguments = [.. before, parts[0]];
      int code;
      using (var says = new StreamWriter(Environment.GetEnvironmentVariable("SAYS") ?? "/tmp/says") { AutoFlush = true }) {
        Console.SetOut(says);
        Console.SetError(says);
        try {
          var result = entry.Invoke(null, new object[] { arguments });
          code = result is Task<int> later ? await later : result is int now ? now : 0;
        } catch (Exception e) {
          says.WriteLine(e);
          code = 3;
        }
        Console.SetOut(answers);
      }
      answers.WriteLine(code);
      answers.Flush();
    }
  }
}
