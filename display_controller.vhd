library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity display_controller is
  port(RST        : in  std_logic;
       CLK        : in  std_logic;
       DATO_RX_OK : in  std_logic;
       DATO_RX    : in  std_logic_vector(7 downto 0);
       DP         : out std_logic;
       SEG_AG     : out std_logic_vector(6 downto 0);  -- gfedcba
       AND_70     : out std_logic_vector(7 downto 0));
end display_controller;

architecture rtl of display_controller is
--constant CTE_ANDS      : integer :=100000;   -- para la implementacion
constant CTE_ANDS      : integer := 200;  -- para la simulacion

signal dato_rx_reg : std_logic_vector(31 downto 0);
signal mux_out     : std_logic_vector(3 downto 0);
signal seg_reg     : std_logic_vector(6 downto 0);
signal counter_reg : integer range 0 to CTE_ANDS-1;
signal contador : unsigned(2 downto 0) := (others => '0');
signal pre_out     : std_logic := '0';
signal display_enable : std_logic_vector(7 downto 0);
signal punto     : std_logic := '0';

begin

--Registro de desplazamiento
process (clk, rst)
begin
    if rst = '1' then
        dato_rx_reg <= (others => '0');
    elsif rising_edge(clk) then
        if DATO_RX_OK = '1' then
            dato_rx_reg <= dato_rx_reg(23 downto 0) & DATO_RX;
        end if;
    end if;
end process;

--Prescaler
process (clk, rst)
begin  -- process
if rst = '1' then
  counter_reg   <= 0;
elsif clk'event and clk = '1' then
  if counter_reg = CTE_ANDS-1 then
    counter_reg <= 0;
  else
    counter_reg <= counter_reg+1;
  end if;
end if;
end process;

process (clk, rst)
begin  -- process
if rst = '1' then
  pre_out   <= '0';
elsif clk'event and clk = '1' then
  if counter_reg = CTE_ANDS-1 then
    pre_out <= '1';
  else
    pre_out <= '0';
  end if;
end if;
end process;


-- Contador de 3 bits
process (clk, rst)
begin
    if rst = '1' then
        contador <= (others => '0');
    elsif rising_edge(clk) then
        if pre_out = '1' then
            if contador = "111" then
                contador <= (others => '0');
            else
                contador <= contador + 1;
            end if;
        end if;
    end if;
end process;

--Multiplexor
process (clk, rst)
begin
    if rst = '1' then
        mux_out <= (others => '0');
    elsif rising_edge(clk) then
        case contador is
            when "000" => mux_out <= dato_rx_reg(3 downto 0);
            when "001" => mux_out <= dato_rx_reg(7 downto 4);
            when "010" => mux_out <= dato_rx_reg(11 downto 8);
            when "011" => mux_out <= dato_rx_reg(15 downto 12);
            when "100" => mux_out <= dato_rx_reg(19 downto 16);
            when "101" => mux_out <= dato_rx_reg(23 downto 20);
            when "110" => mux_out <= dato_rx_reg(27 downto 24);
            when "111" => mux_out <= dato_rx_reg(31 downto 28);
            when others => mux_out <= dato_rx_reg(3 downto 0);
        end case;
    end if;
end process;

--Decodifcador HEX TO 7 SEG
process (clk, rst)
begin
    if rst = '1' then
        seg_reg <= (others => '1'); -- Apaga el display en reset
    elsif rising_edge(clk) then
        case mux_out is
            when "0000" => seg_reg <= "1000000"; -- 0
            when "0001" => seg_reg <= "1111001"; -- 1
            when "0010" => seg_reg <= "0100100"; -- 2
            when "0011" => seg_reg <= "0110000"; -- 3
            when "0100" => seg_reg <= "0011001"; -- 4
            when "0101" => seg_reg <= "0010010"; -- 5
            when "0110" => seg_reg <= "0000010"; -- 6
            when "0111" => seg_reg <= "1111000"; -- 7
            when "1000" => seg_reg <= "0000000"; -- 8
            when "1001" => seg_reg <= "0010000"; -- 9
            when "1010" => seg_reg <= "0001000"; -- A
            when "1011" => seg_reg <= "0000011"; -- B
            when "1100" => seg_reg <= "1000110"; -- C
            when "1101" => seg_reg <= "0100001"; -- D
            when "1110" => seg_reg <= "0000110"; -- E
            when "1111" => seg_reg <= "0001110"; -- F
            when others => seg_reg <= "1111111"; -- Apagar el display en caso de error
        end case;
    end if;
end process;

-- Decodificador 3 a 8
process (contador)
begin
    case contador is
        when "000" => display_enable <= "11111110"; -- Desactiva D0 (antes estaba activo)
        when "001" => display_enable <= "11111101"; -- Desactiva D1
        when "010" => display_enable <= "11111011"; -- Desactiva D2
        when "011" => display_enable <= "11110111"; -- Desactiva D3
        when "100" => display_enable <= "11101111"; -- Desactiva D4
        when "101" => display_enable <= "11011111"; -- Desactiva D5
        when "110" => display_enable <= "10111111"; -- Desactiva D6
        when "111" => display_enable <= "01111111"; -- Desactiva D7
        when others => display_enable <= "11111111"; -- Apagar todo en caso de error
    end case;
end process;


-- Circuito combinacional para activar los puntos decimales en D2, D4 y D6
punto <= '0' when (contador = "010" or contador = "100" or contador = "110") else '1';


-- Registro de almacenamiento para SEG_AG
process (clk, rst)
begin
    if rst = '1' then
        SEG_AG <= (others => '1');
    elsif rising_edge(clk) then
        SEG_AG <= seg_reg;
    end if;
end process;




-- Registro de almacenamiento de salida AND_70
process (clk, rst)
begin
    if rst = '1' then
        AND_70 <= (others => '1');
    elsif rising_edge(clk) then
        AND_70 <= display_enable;
    end if;
end process;



-- Registro de almacenamiento de salida DP
process (clk, rst)
begin
    if rst = '1' then
        DP <= '1';
    elsif rising_edge(clk) then
        DP <= punto;
    end if;
end process;
		

end;