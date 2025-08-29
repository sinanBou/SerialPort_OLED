library ieee;
    use ieee.std_logic_1164.all;
    use ieee.numeric_std.all;
    
    
    entity spi_controller is
      port ( CLK         : in  std_logic;
             RST         : in  std_logic;
             DATA_SPI_OK : in  std_logic;
             DATA_SPI    : in  std_logic_vector (8 downto 0);
             D_C         : out std_logic;
             CS          : out std_logic;
             SDIN        : out std_logic;
             SCLK        : out std_logic;
             END_SPI     : out std_logic);
    end spi_controller;
    
    
    architecture rtl of spi_controller is
      signal reg_data : std_logic_vector(7 downto 0);
      signal reg_dc   : std_logic;
      signal data_out  : std_logic_vector(7 downto 0);
      signal contador_mux : INTEGER range 0 to 15 := 0;
      signal bit_out : std_logic;
      constant N1 : integer := 28;  -- 280 ns / 10 ns
      signal counter : integer range 0 to N1-1 := 0;
      signal fc_reg  : std_logic;
      signal FC: std_logic ;
      signal sclk_reg : std_logic;
      signal CE: std_logic;
      signal end_spi_reg : std_logic;
      signal BUSY : std_logic;
    
    begin
    --Registro de DATA_SPI
    process(CLK, RST)
      begin
        if RST = '1' then
          reg_data <= (others => '0');
          reg_dc   <= '0';
        elsif rising_edge(CLK) then
          if DATA_SPI_OK = '1' then
            reg_data <= DATA_SPI(7 downto 0); -- Datos
            reg_dc   <= DATA_SPI(8);         -- MSB como D_C
          end if;
        end if;
      end process;
      data_out <= reg_data;
      D_C  <= reg_dc;
      
  
   --Cotador de bits  
    process(CLK, RST)
    begin
      if RST = '1' then
        contador_mux <= 0;
      elsif rising_edge(CLK) then
            if BUSY = '0' then
                contador_mux <= 0;
            elsif CE = '1' then
                if contador_mux < 9 then
                  contador_mux <= contador_mux + 1;
                else
                  contador_mux <= 0;
                end if;
          end if;
       end if;
    end process;
    
        
        
        
    -- Salida serial: seleccionar bit según contador
    bit_out <= data_out(7 - contador_mux) when contador_mux <= 7 else '0'; -- MSB primero 
      
    -- Registro de salida SDIN sincronizado con CE (cada flanco de subida de SCLK)
    process(CLK, RST)
    begin
      if RST = '1' then
        SDIN <= '0';
      elsif rising_edge(CLK) then
        if CE = '1' then
          SDIN <= bit_out;
        end if;
      end if;
    end process;
    
    --Preescaler para la generación de FC
    process(CLK, RST)
      begin
        if RST = '1' then
          counter <= 0;
          fc_reg  <= '0';
        elsif rising_edge(CLK) then
          if BUSY = '0' then
              counter <= 0;
              fc_reg  <= '0';
          else
              if counter = N1 - 1 then
                counter <= 0;
                fc_reg  <= '1';  -- Genera un pulso
              else
                counter <= counter + 1;
                fc_reg  <= '0';  -- Resto del tiempo, en '0'
              end if;
          end if;
        end if;
      end process;
    
      FC <= fc_reg;
    --Generación de la señal SCLK
    process(clk, rst)
    begin
      if rst = '1' then
        sclk_reg <= '1';
      elsif rising_edge(clk) then
        if BUSY = '0' then
          sclk_reg <= '1';
        else
          if contador_mux = 9 then
            sclk_reg <= '1';
          elsif contador_mux = 8 and fc = '1' then
            sclk_reg <= '1';
          elsif fc = '1' then
            sclk_reg <= not sclk_reg;
          end if;
        end if;
      end if;
    end process;
        
    SCLK <= sclk_reg;
      
    --Señal CE mediante circuito combinacional
    CE <= '1' when (FC = '1' and sclk_reg = '1') else '0';
    
    --Circuito combinacional para END_SPI
    end_spi_reg <= '1' when contador_mux = 9 else '0';
    END_SPI <= end_spi_reg; 
    
    --Circuito secuencial para la señar BUSY
    process(CLK, RST)
    begin
      if RST = '1' then
        BUSY <= '0';
      elsif rising_edge(CLK) then
        if DATA_SPI_OK = '1' then
          BUSY <= '1';
        elsif end_spi_reg = '1' then
          BUSY <= '0';
        end if;
      end if;
    end process;
    
    --Circuito combinacional para la señal CS
    CS <= '0' when BUSY = '1' else '1';
    
        
    
      
      
    end rtl;