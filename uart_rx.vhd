--------------------------------------------------------------------------------
-- UART Receiver with AXIS Output
-- Receives 8 data bits LSB first
-- Outputs received data over AXIS interface
-- Tuser indicates parity error (1 = error, 0 = no error)
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_rx is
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
        
        -- UART RX input
        rx          : in  std_logic;
        
        -- AXIS output interface
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tuser  : out std_logic  -- Parity error indicator
    );
end uart_rx;

architecture rtl of uart_rx is
    
    -- Baud rate generator
    constant C_BAUD_DIV : integer := G_CLK_FREQ / G_BAUD_RATE;
    signal baud_counter : integer range 0 to C_BAUD_DIV-1;
    signal baud_tick    : std_logic;
    signal sample_tick  : std_logic;
    
    -- RX synchronizer
    signal rx_sync      : std_logic_vector(2 downto 0);
    signal rx_filtered  : std_logic;
    
    -- State machine
    type state_type is (IDLE, START_BIT, DATA_BITS, PARITY_BIT, STOP_BIT1, STOP_BIT2, DONE);
    signal state        : state_type;
    signal prev_state   : state_type;
    
    -- Data registers
    signal data_reg     : std_logic_vector(7 downto 0);
    signal bit_counter  : integer range 0 to 7;
    signal parity_calc  : std_logic;
    signal parity_recv  : std_logic;
    signal parity_error : std_logic;
    
    -- AXIS handshake
    signal data_ready   : std_logic;
    
begin

    -- Baud rate generator - samples at 16x baud rate for start bit detection
    -- and at baud rate for data sampling
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                baud_counter <= 0;
                baud_tick <= '0';
                sample_tick <= '0';
                prev_state <= IDLE;
            else
                baud_tick <= '0';
                sample_tick <= '0';
                prev_state <= state;
                
                -- Reset counter when transitioning to START_BIT
                if state = START_BIT and prev_state = IDLE then
                    baud_counter <= C_BAUD_DIV / 2;
                elsif state = IDLE then
                    -- 16x oversampling for start bit detection
                    if baud_counter = (C_BAUD_DIV/16) - 1 then
                        baud_counter <= 0;
                        sample_tick <= '1';
                    else
                        baud_counter <= baud_counter + 1;
                    end if;
                else
                    -- Normal baud rate sampling for all other states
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
    
    -- RX input synchronizer (3-stage to prevent metastability)
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                rx_sync <= (others => '1');
            else
                rx_sync <= rx_sync(1 downto 0) & rx;
            end if;
        end if;
    end process;
    
    rx_filtered <= rx_sync(2);
    
    -- UART RX state machine
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                data_reg <= (others => '0');
                bit_counter <= 0;
                parity_calc <= '0';
                parity_recv <= '0';
                parity_error <= '0';
                data_ready <= '0';
            else
                -- Default
                data_ready <= '0';
                
                case state is
                    when IDLE =>
                        bit_counter <= 0;
                        parity_calc <= '0';
                        parity_error <= '0';
                        
                        -- Detect start bit (falling edge)
                        if sample_tick = '1' and rx_filtered = '0' then
                            state <= START_BIT;
                        end if;
                    
                    when START_BIT =>
                        if baud_tick = '1' then
                            if rx_filtered = '0' then
                                -- Valid start bit
                                state <= DATA_BITS;
                                bit_counter <= 0;
                            else
                                -- False start bit
                                state <= IDLE;
                            end if;
                        end if;
                    
                    when DATA_BITS =>
                        if baud_tick = '1' then
                            -- Receive LSB first - shift right and insert at bit 7
                            data_reg(bit_counter) <= rx_filtered;
                            parity_calc <= parity_calc xor rx_filtered;
                            
                            if bit_counter = 7 then
                                -- All data bits received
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
                        if baud_tick = '1' then
                            parity_recv <= rx_filtered;
                            
                            -- Check parity
                            if G_PARITY = "EVEN" then
                                if (parity_calc xor rx_filtered) /= '0' then
                                    parity_error <= '1';
                                end if;
                            elsif G_PARITY = "ODD" then
                                if (parity_calc xor rx_filtered) /= '1' then
                                    parity_error <= '1';
                                end if;
                            end if;
                            
                            state <= STOP_BIT1;
                        end if;
                    
                    when STOP_BIT1 =>
                        if baud_tick = '1' then
                            if G_STOP_BITS = 2 then
                                state <= STOP_BIT2;
                            else
                                state <= DONE;
                                data_ready <= '1';
                            end if;
                        end if;
                    
                    when STOP_BIT2 =>
                        if baud_tick = '1' then
                            state <= DONE;
                            data_ready <= '1';
                        end if;
                    
                    when DONE =>
                        -- Wait for AXIS handshake
                        data_ready <= '1';
                        if m_axis_tready = '1' then
                            state <= IDLE;
                            data_ready <= '0';
                        end if;
                        
                end case;
            end if;
        end if;
    end process;
    
    -- AXIS output signals
    m_axis_tdata  <= data_reg;
    m_axis_tvalid <= data_ready;
    m_axis_tuser  <= parity_error;
    
end rtl;
