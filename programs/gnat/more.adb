with Ada.Text_IO; use Ada.Text_IO;

procedure Main is
   type Hour is range 0 .. 23;

   Now : Hour := 21;
begin
   for Step in 1 .. 2 loop
      Now := Now + 1;
      Put_Line ("It is" & Now'Image & " o'clock.");
   end loop;
end Main;
