import java.io.*;
import java.lang.reflect.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;

/**
 * Keeps a compiler that runs on the JVM loaded, so that it can answer at once.
 * Reads a file name per line, writes what the compiler says to /tmp/says and
 * answers with the exit code. Each branch calls what the command itself calls.
 *
 *   java -cp ... Warm javac|scalac|effekt [fixed arguments]
 */
public class Warm {
    /** Some compilers remember System.err when they load, so it can't be replaced later. */
    static final class Switch extends OutputStream {
        OutputStream to = OutputStream.nullOutputStream();
        public void write(int b) throws IOException { to.write(b); }
        public void write(byte[] b, int from, int length) throws IOException { to.write(b, from, length); }
        public void flush() throws IOException { to.flush(); }
    }

    interface Compiler { int run(String[] arguments) throws Exception; }

    public static void main(String[] a) throws Exception {
        PrintStream answers = System.out;
        Switch says = new Switch();
        PrintStream out = new PrintStream(says, true, StandardCharsets.UTF_8);
        System.setOut(out);
        System.setErr(out);
        Compiler compiler = switch (a[0]) {
            case "javac" -> javac(out);
            case "scalac" -> scalac();
            case "effekt" -> effekt();
            default -> throw new IllegalArgumentException(a[0]);
        };
        BufferedReader in = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
        for (String line; (line = in.readLine()) != null; ) {
            // <file> [extra arguments]
            String[] words = line.split(" ");
            String[] arguments = new String[a.length - 1 + words.length];
            System.arraycopy(a, 1, arguments, 0, a.length - 1);
            System.arraycopy(words, 1, arguments, a.length - 1, words.length - 1);
            arguments[arguments.length - 1] = words[0];
            int code;
            try (OutputStream file = new BufferedOutputStream(Files.newOutputStream(Path.of(System.getenv().getOrDefault("SAYS", "/tmp/says"))))) {
                says.to = file;
                try {
                    code = compiler.run(arguments);
                } catch (Throwable e) {
                    (e instanceof InvocationTargetException i ? i.getCause() : e).printStackTrace(out);
                    code = 3;
                }
                out.flush();
                says.to = OutputStream.nullOutputStream();
            }
            answers.println(code);
            answers.flush();
        }
    }

    static Compiler javac(PrintStream out) throws Exception {
        Method compile = Class.forName("com.sun.tools.javac.Main").getMethod("compile", String[].class, PrintWriter.class);
        return arguments -> (Integer) compile.invoke(null, arguments, new PrintWriter(out, true));
    }

    static Compiler scalac() throws Exception {
        Method process = Class.forName("dotty.tools.dotc.Main").getMethod("process", String[].class);
        return arguments -> {
            Object reporter = process.invoke(null, (Object) arguments);
            return (Boolean) reporter.getClass().getMethod("hasErrors").invoke(reporter) ? 1 : 0;
        };
    }

    static Compiler effekt() throws Exception {
        Object main = Class.forName("effekt.Main$").getField("MODULE$").get(null);
        Method parse = main.getClass().getDeclaredMethod("parseArgs", String[].class);
        parse.setAccessible(true);
        Constructor<?> driver = Class.forName("effekt.Main$$anon$2").getDeclaredConstructor();
        driver.setAccessible(true);
        Object[] d = { driver.newInstance() };
        return arguments -> {
            Object config = parse.invoke(main, (Object) arguments);
            Class<?> type = Class.forName("effekt.Driver");
            type.getMethod("compileFile", String.class, config.getClass(), String.class).invoke(d[0], arguments[arguments.length - 1], config, "UTF-8");
            Object context = type.getMethod("context").invoke(d[0]);
            return (Boolean) Class.forName("effekt.context.Context").getMethod("hasErrors").invoke(context) ? 1 : 0;
        };
    }
}
