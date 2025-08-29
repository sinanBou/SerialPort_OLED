library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity receiver is
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    rx          : in  std_logic;
    dato_rx     : out std_logic_vector(7 downto 0);
    error_recep : out std_logic;
    DATO_RX_OK  : out std_logic);
end receiver;

architecture rtl of receiver is

 constant DIVISOR : integer := 31;
 signal counter   : integer range 0 to DIVISOR - 1 := 0;
 signal tsmp : std_logic;
 signal samples : std_logic_vector(13 downto 0) := (others => '0');
 signal sample_count : integer range 0 to 14 := 0;
  signal fc_samples : std_logic;
 signal bit_sample : std_logic;
 signal rx_shift_reg : std_logic_vector(10 downto 0) := (others => '0');
 signal rx_bit_count : integer range 0 to 11 := 0;
 signal fc_bits_count : std_logic;
 signal dato_rx_reg    : std_logic_vector(7 downto 0);
 signal error_recep_reg : std_logic;
 signal DATO_RX_OK_reg  : std_logic;
 type state_type is (idle, receiving, verifying, outputing);
 signal current_state, next_state : state_type := idle;
 signal valid_frame : std_logic;
 signal ce_dato_rx : std_logic := '0';
 signal ce_samples : std_logic;
 signal ce_count : std_logic;
 signal ce_prescaler : std_logic;




begin  -- rtl 
    --Preescaler
    process(clk, rst)
    begin
        if rst = '1' then
            counter <= 0;
            tsmp   <= '0';
        elsif rising_edge(clk) then
         if ce_prescaler = '1' then
            if counter = DIVISOR - 1 then
                counter <= 0;
                tsmp   <= '1';  -- Pulso de 1 ciclo cada 31 ciclos
            else
                counter <= counter + 1;
                tsmp   <= '0';
            end if;
         else
            counter <= 0;
            tsmp <= '0';
         end if;
        end if;
    end process;
    
    --Registro de desplazamiento para las muestras
    process(clk, rst)
    begin
        if rst = '1' then
            samples <= (others => '1');
        elsif rising_edge(clk) then
            if tsmp = '1' then
                -- Desplazamiento a la derecha, RX entra en el MSB, no importa el orden solo interesa el numero de 1 y 0
                samples <= rx & samples(13 downto 1);
            end if;
        end if;
    end process;
    
    -- Contador de muestras
    process(clk, rst)
    begin
        if rst = '1' then
            sample_count <= 0;
            fc_samples <= '0';
        elsif rising_edge(clk) then
            fc_samples <= '0';
            if ce_samples = '1'  then
                if  tsmp = '1' then 
                    if sample_count = 13 then
                        sample_count <= 0; 
                        fc_samples <= '1';
                    else
                        sample_count <= sample_count + 1;
                    end if;
                end if;
            else
                sample_count <= 0;
                fc_samples <= '0';
            end if;
        end if;
    end process;
    
    --Determinar el bit
    process(all)
        variable ones  : integer := 0;
        variable zeros : integer := 0;
    begin
        ones  := 0;
        zeros := 0;
    
        for i in samples'range loop
            if samples(i) = '1' then
                ones := ones + 1;
            else
                zeros := zeros + 1;
            end if;
        end loop;
    
        if zeros > ones then
            bit_sample <= '0';
        else
            bit_sample <= '1';
        end if;
    end process;
    
    --Registro de desplazamiento para los bits que se reciban
    process(clk, rst)
    begin
        if rst = '1' then
            rx_shift_reg <= (others => '1');
        elsif rising_edge(clk) then
            if fc_samples = '1' then
                rx_shift_reg <= rx_shift_reg(9 downto 0) & bit_sample;
            end if;
        end if;
    end process;
    
    -- Contador de bits recibidos (11 bits: start + 8 data + parity + stop)
    process(clk, rst)
    begin
        if rst = '1' then
            rx_bit_count <= 0;
            fc_bits_count <= '0';
        elsif rising_edge(clk) then
        fc_bits_count <= '0';
            if ce_count = '1'  then
                if fc_samples = '1' then
                    if rx_bit_count = 10 then
                        -- Termina recepción de 11 bits
                        rx_bit_count <= 0;
                        fc_bits_count <= '1';
                    else
                        rx_bit_count <= rx_bit_count + 1;
                    end if;
                 end if;
             else
                    rx_bit_count <= 0;
                    fc_bits_count <= '0';
            end if;
        end if;
    end process;
    
    process(all)
        variable parity_count : integer := 0;
    begin
        valid_frame <= '0';
    
        if current_state = verifying then  
            parity_count := 0;
    
            for i in 2 to 9 loop
                if rx_shift_reg(i) = '1' then
                    parity_count := parity_count + 1;
                end if;
            end loop;
    
            if rx_shift_reg(10) = '0' and rx_shift_reg(0) = '1' then
                if (parity_count mod 2 = 0 and rx_shift_reg(1) = '1') or
                   (parity_count mod 2 = 1 and rx_shift_reg(1) = '0') then
                    valid_frame <= '1';
                end if;
            end if;
        end if;
    end process;
    
    
    

    -- Proceso de la FSM
    process(clk, rst)
    begin
        if rst = '1' then
            current_state <= idle;
        elsif rising_edge(clk) then
            current_state <= next_state;
        end if;
    end process;
    
    -- Lógica combinacional de la FSM
    process(all)
    begin
        -- Valores por defecto
        next_state       <= current_state;
        DATO_RX_OK_reg   <= '0';
        error_recep_reg  <= '0';
        ce_dato_rx <= '0';

    
        case current_state is
    
            when idle =>
                if rx = '0' then
                    next_state <= receiving;
                end if;
    
            when receiving =>
                if fc_bits_count = '1' then
                    next_state <= verifying;
                end if;
    
            when verifying =>
                if valid_frame = '1' then
                    ce_dato_rx <= '1';       -- Solo si verificación fue correcta
                    next_state <= outputing;
                else
                    error_recep_reg <= '1';
                    next_state <= idle;
                end if;
            when outputing =>
                DATO_RX_OK_reg <= '1';
                next_state     <= idle;
    
        end case;
    end process;
    
    -- Registro para darata_rx con CE
    process(clk, rst)
    begin
        if rst = '1' then
            dato_rx_reg <= (others => '0');
        elsif rising_edge(clk) then
            if ce_dato_rx = '1' then
                for i in 0 to 7 loop
                    dato_rx_reg(i) <= rx_shift_reg(9 - i);  -- Invierte los bits
                end loop;
            end if;
        end if;
    end process;

    
    -- Asignación final a salidas
    dato_rx <= dato_rx_reg;
    error_recep <= error_recep_reg;
    DATO_RX_OK  <= DATO_RX_OK_reg;
    
    process(current_state)
    begin
        -- Valores por defecto
        ce_prescaler <= '0';
        ce_samples  <= '0';
        ce_count  <= '0';
        case current_state is
            when receiving =>
                -- Se habilitan los módulos necesarios
                ce_prescaler <= '1';
                ce_samples  <= '1';
                ce_count  <= '1';
                
            when others =>
                ce_prescaler <= '0';
                ce_samples  <= '0';
                ce_count  <= '0';
        end case;
    end process;
    
    


end rtl;
