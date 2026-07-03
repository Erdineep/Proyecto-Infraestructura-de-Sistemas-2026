with Ada.Text_IO;        use Ada.Text_IO;
with Ada.Integer_Text_IO; use Ada.Integer_Text_IO;

procedure Space_Invaders is

   ANCHO      : constant Integer := 80;
   ALTO       : constant Integer := 24;
   NUM_NAVES  : constant Integer := 16;
   MAX_BALAS  : constant Integer := 10;

   Canon_X      : Integer := 40;
   Juego_Activo : Boolean := True;
   pragma Volatile (Juego_Activo);

   -- Estado de naves
   type Nave_Info is record
      X    : Integer;
      Y    : Integer;
      Viva : Boolean;
   end record;
   Naves_Estado : array (1 .. NUM_NAVES) of Nave_Info;
   Direccion    : Integer := 1;

   -- Estado de balas (compartido, visible para Redibujar)
   type Bala_Info is record
      X      : Integer;
      Y      : Integer;
      Activa : Boolean;
   end record;
   Balas_Estado : array (1 .. MAX_BALAS) of Bala_Info :=
      (others => (X => 0, Y => 0, Activa => False));

   -- Convierte Integer a String sin el espacio inicial de Integer'Image
   function Int_To_Str (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      return S (S'First + 1 .. S'Last);
   end Int_To_Str;

   -- Mover cursor ANSI
   procedure Goto_XY (Row, Col : Integer) is
   begin
      Put (ASCII.ESC & "[" & Int_To_Str (Row) & ";" & Int_To_Str (Col) & "H");
   end Goto_XY;

   -- =========================================================
   -- TASK TECLADO
   -- =========================================================
   task Teclado is
      entry Leer (C : out Character);
   end Teclado;

   task body Teclado is
      Ch : Character;
   begin
      loop
         exit when not Juego_Activo;
         Get_Immediate (Ch);
         select
            accept Leer (C : out Character) do
               C := Ch;
            end Leer;
         or
            delay 0.05;
         end select;
      end loop;
   end Teclado;

   -- =========================================================
   -- TASK MOVIMIENTO NAVES (todas juntas)
   -- =========================================================
   task Movimiento_Naves;

   task body Movimiento_Naves is
      Limite_Der : Integer;
      Limite_Izq : Integer;
   begin
      loop
         exit when not Juego_Activo;
         delay 0.3;

         -- Encontrar límites actuales
         Limite_Der := 1;
         Limite_Izq := ANCHO;
         for I in 1 .. NUM_NAVES loop
            if Naves_Estado (I).Viva then
               if Naves_Estado (I).X + 4 > Limite_Der then
                  Limite_Der := Naves_Estado (I).X + 3;
               end if;
               if Naves_Estado (I).X < Limite_Izq then
                  Limite_Izq := Naves_Estado (I).X;
               end if;
            end if;
         end loop;

         -- Cambiar dirección si alguna nave toca el borde
         if Limite_Der >= ANCHO - 1 then
            Direccion := -1;
         elsif Limite_Izq <= 2 then
            Direccion := 1;
         end if;

         -- Mover todas las naves
         for I in 1 .. NUM_NAVES loop
            if Naves_Estado (I).Viva then
               Naves_Estado (I).X := Naves_Estado (I).X + Direccion;
            end if;
         end loop;
      end loop;
   end Movimiento_Naves;

   -- =========================================================
   -- TASK TYPE NAVE (solo maneja colisiones)
   -- =========================================================
   task type Nave is
      entry Inicializar (ID : in Integer; X : in Integer; Y : in Integer);
      entry Colision;
   end Nave;

   task body Nave is
      Mi_ID : Integer;
   begin
      accept Inicializar (ID : in Integer; X : in Integer; Y : in Integer) do
         Mi_ID                  := ID;
         Naves_Estado (ID).X    := X;
         Naves_Estado (ID).Y    := Y;
         Naves_Estado (ID).Viva := True;
      end Inicializar;

      loop
         exit when not Juego_Activo;
         exit when not Naves_Estado (Mi_ID).Viva;
         select
            accept Colision do
               Naves_Estado (Mi_ID).Viva := False;
            end Colision;
         or
            delay 0.5;
         end select;
      end loop;
   end Nave;

   Naves_Tasks : array (1 .. NUM_NAVES) of Nave;

   -- =========================================================
   -- TASK TYPE BALA
   -- =========================================================
   task type Bala is
      entry Inicializar (X : in Integer; Slot : in Integer);
   end Bala;

   type Bala_Ptr is access Bala;

   task body Bala is
      Bala_X   : Integer;
      Mi_Slot  : Integer;
   begin
      accept Inicializar (X : in Integer; Slot : in Integer) do
         Bala_X  := X;
         Mi_Slot := Slot;
         Balas_Estado (Slot).X      := X;
         Balas_Estado (Slot).Y      := ALTO - 2;
         Balas_Estado (Slot).Activa := True;
      end Inicializar;

      loop
         delay 0.05;
         Balas_Estado (Mi_Slot).Y := Balas_Estado (Mi_Slot).Y - 1;

         exit when Balas_Estado (Mi_Slot).Y <= 1;

         -- Verificar colision con naves
         for I in 1 .. NUM_NAVES loop
            if Naves_Estado (I).Viva and then
               abs (Naves_Estado (I).X - Bala_X) <= 3 and then
               abs (Naves_Estado (I).Y - Balas_Estado (Mi_Slot).Y) <= 1
            then
               select
                  Naves_Tasks (I).Colision;
               or
                  delay 0.1;
               end select;
               Balas_Estado (Mi_Slot).Activa := False;
               exit;
            end if;
         end loop;

         exit when not Balas_Estado (Mi_Slot).Activa;
      end loop;

      Balas_Estado (Mi_Slot).Activa := False;
   end Bala;

   -- =========================================================
   -- Redibujar pantalla
   -- =========================================================
   procedure Redibujar is
   begin
      -- Limpiar pantalla
      Put (ASCII.ESC & "[2J");
      Put (ASCII.ESC & "[H");

      -- Dibujar naves vivas
      for I in 1 .. NUM_NAVES loop
         if Naves_Estado (I).Viva then
            Goto_XY (Naves_Estado (I).Y, Naves_Estado (I).X);
            Put ("<++>");
         end if;
      end loop;

      -- Dibujar balas activas
      for I in 1 .. MAX_BALAS loop
         if Balas_Estado (I).Activa then
            Goto_XY (Balas_Estado (I).Y, Balas_Estado (I).X);
            Put ("|");
         end if;
      end loop;

      -- Dibujar canon
      Goto_XY (ALTO, Canon_X - 1);
      Put ("^A^");

      -- Instrucciones en la ultima fila+1 (si cabe) o fila 1
      Goto_XY (1, 1);
      Put ("A/D:mover  W:disparar  Q:salir");

      -- Cursor fuera de zona visible
      Goto_XY (ALTO - 1, 1);
   end Redibujar;

   function Quedan_Naves return Boolean is
   begin
      for I in 1 .. NUM_NAVES loop
         if Naves_Estado (I).Viva then
            return True;
         end if;
      end loop;
      return False;
   end Quedan_Naves;

   -- Encuentra un slot libre para una nueva bala
   function Slot_Libre return Integer is
   begin
      for I in 1 .. MAX_BALAS loop
         if not Balas_Estado (I).Activa then
            return I;
         end if;
      end loop;
      return 0; -- sin slot libre
   end Slot_Libre;

   Input_Char : Character;
   Hay_Input  : Boolean;
   Slot       : Integer;

begin
   -- Inicializa naves en dos filas de 8
   for I in 1 .. 8 loop
      Naves_Tasks (I).Inicializar (I, 5 + I * 9, 4);
   end loop;
   for I in 1 .. 8 loop
      Naves_Tasks (I + 8).Inicializar (I + 8, 5 + I * 9, 7);
   end loop;

   -- Loop principal
   while Juego_Activo and Quedan_Naves loop

      select
         Teclado.Leer (Input_Char);
         Hay_Input := True;
      or
         delay 0.05;
         Hay_Input := False;
      end select;

      if Hay_Input then
         case Input_Char is
            when 'a' | 'A' =>
               if Canon_X > 3 then
                  Canon_X := Canon_X - 1;
               end if;
            when 'd' | 'D' =>
               if Canon_X < ANCHO - 3 then
                  Canon_X := Canon_X + 1;
               end if;
            when 'w' | 'W' =>
               Slot := Slot_Libre;
               if Slot > 0 then
                  declare
                     Nueva_Bala : Bala_Ptr := new Bala;
                  begin
                     Nueva_Bala.Inicializar (Canon_X, Slot);
                  end;
               end if;
            when 'q' | 'Q' =>
               Juego_Activo := False;
            when others => null;
         end case;
      end if;

      if not Quedan_Naves then
         Juego_Activo := False;
      end if;

      if Juego_Activo then
         Redibujar;
      end if;

   end loop;

   Juego_Activo := False;
   Put (ASCII.ESC & "[2J");
   Put (ASCII.ESC & "[H");
   if Quedan_Naves then
      Put_Line ("Juego terminado.");
   else
      Put_Line ("Ganaste! Todas las naves destruidas.");
   end if;

end Space_Invaders;