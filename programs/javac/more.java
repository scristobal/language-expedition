sealed interface Shape {}
record Circle(double radius) implements Shape {}
record Square(double side) implements Shape {}

double area(Shape shape) {
    return switch (shape) {
        case Circle(var radius) -> Math.PI * radius * radius;
        case Square(var side) -> side * side;
    };
}

void main() {
    IO.println(area(new Square(3)));
    IO.println("%.2f".formatted(area(new Circle(1))));
}
