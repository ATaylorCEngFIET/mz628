--------------------------------------------------------------------------------
-- UART Transmitter with AXIS Input
-- Transmits 8 data bits LSB first
-- Receives data to transmit via AXIS interface
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_tx is
    generic (
        G_CLK_FREQ  : integer := 100_000_000;  -- Clock frequency in Hz
        G_BAUD_RATE : integer := 115200;        -- Baud rate
        G_PARITY    : string  := "NONE";        -- "NONE", "EVEN", "ODD"
        G_STOP_BITS : integer := 1              -- 1 or 2 stop bits
    );
    port (
        -- Clock and reset
        clk         : in  std_logic;
        rst         : in  std_logic;
        
        -- UART TX output
        tx          : out std_logic;
        
        -- AXIS input interface
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic
    );
end uart_tx;

architecture rtl of uart_tx is
    
    -- Baud rate generator
    constant C_BAUD_DIV : integer := G_CLK_FREQ / G_BAUD_RATE;
    signal baud_counter : integer range 0 to C_BAUD_DIV-1;
    signal baud_tick    : std_logic;
    
    -- State machine
    type state_type is (IDLE, START_BIT, DATA_BITS, PARITY_BIT, STOP_BIT1, STOP_BIT2);
    signal state        : state_type;
    
    -- Data registers
    signal data_reg     : std_logic_vector(7 downto 0);
    signal bit_counter  : integer range 0 to 7;
    signal parity_calc  : std_logic;
    signal tx_reg       : std_logic;
    signal ready_reg    : std_logic;
    
begin

    -- Baud rate generator
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                baud_counter <= 0;
                baud_tick <= '0';
            else
                baud_tick <= '0';
                
                if state = IDLE then
                    baud_counter <= 0;
                else
                    if baud_counter = C_BAUD_DIV - 1 then
                        baud_counter <= 0;
                        baud_tick <= '1';
                    else
                        baud_counter <= baud_counter + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;
    
    -- UART TX state machine
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                data_reg <= (others => '0');
                bit_counter <= 0;
                parity_calc <= '0';
                tx_reg <= '1';
                ready_reg <= '1';
            else
                case state is
                    when IDLE =>
                        tx_reg <= '1';  -- Idle state is high
                        ready_reg <= '1';
                        
                        -- Accept new data when valid
                        if s_axis_tvalid = '1' then
                            data_reg <= s_axis_tdata;
                            state <= START_BIT;
                            ready_reg <= '0';
                            parity_calc <= '0';
                        end if;
                    
                    when START_BIT =>
                        tx_reg <= '0';  -- Start bit is low
                        if baud_tick = '1' then
                            state <= DATA_BITS;
                            bit_counter <= 0;
                        end if;
                    
                    when DATA_BITS =>
                        -- Transmit LSB first
                        tx_reg <= data_reg(0);
                        parity_calc <= parity_calc xor data_reg(0);
                        
                        if baud_tick = '1' then
                            data_reg <= '0' & data_reg(7 downto 1);  -- Shift right
                            
                            if bit_counter = 7 then
                                -- All data bits transmitted
                                if G_PARITY = "NONE" then
                                    state <= STOP_BIT1;
                                else
                                    state <= PARITY_BIT;
                                end if;
                            else
                                bit_counter <= bit_counter + 1;
                            end if;
                        end if;
                    
                    when PARITY_BIT =>
                        -- Transmit parity bit
                        if G_PARITY = "EVEN" then
                            tx_reg <= parity_calc;
                        elsif G_PARITY = "ODD" then
                            tx_reg <= not parity_calc;
                        end if;
                        
                        if baud_tick = '1' then
                            state <= STOP_BIT1;
                        end if;
                    
                    when STOP_BIT1 =>
                        tx_reg <= '1';  -- Stop bit is high
                        if baud_tick = '1' then
                            if G_STOP_BITS = 2 then
                                state <= STOP_BIT2;
                            else
                                state <= IDLE;
                            end if;
                        end if;
                    
                    when STOP_BIT2 =>
                        tx_reg <= '1';  -- Stop bit is high
                        if baud_tick = '1' then
                            state <= IDLE;
                        end if;
                        
                end case;
            end if;
        end if;
    end process;
    
    -- Output assignments
    tx <= tx_reg;
    s_axis_tready <= ready_reg;
    
end rtl;
