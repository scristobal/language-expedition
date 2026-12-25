with Ada.Text_IO; use Ada.Text_IO;

procedure Main is
   type Item is (Bread, Milk, Apples);

   Prices : constant array (Item) of Natural := (Bread => 3, Milk => 2, Apples => 4);
   Total  : Natural := 0;

   function Name (I : Item) return String is
     (case I is when Bread => "bread", when Milk => "milk", when Apples => "apples");
begin
   for I in Item loop
      Put_Line (Name (I) & ":" & Prices (I)'Image);
      Total := Total + Prices (I);
   end loop;

   Put_Line ("Total:" & Total'Image);
end Main;
