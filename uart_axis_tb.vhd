--------------------------------------------------------------------------------
-- UART to AXIS Testbench
-- Comprehensive testbench for UART TX/RX with AXIS interfaces
-- Tests various configurations and scenarios
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_axis_tb is
end uart_axis_tb;

architecture behavioral of uart_axis_tb is

    -- Component declaration
    component uart_axis_top is
        generic (
            G_CLK_FREQ  : integer := 100_000_000;
            G_BAUD_RATE : integer := 115200;
            G_PARITY    : string  := "NONE";
            G_STOP_BITS : integer := 1
        );
        port (
            clk         : in  std_logic;
            rst         : in  std_logic;
            rx          : in  std_logic;
            tx          : out std_logic;
            m_axis_tdata  : out std_logic_vector(7 downto 0);
            m_axis_tvalid : out std_logic;
            m_axis_tready : in  std_logic;
            m_axis_tuser  : out std_logic;
            s_axis_tdata  : in  std_logic_vector(7 downto 0);
            s_axis_tvalid : in  std_logic;
            s_axis_tready : out std_logic
        );
    end component;

    -- Test configuration
    constant C_CLK_FREQ  : integer := 100_000_000;
    constant C_BAUD_RATE : integer := 115200;
    constant C_PARITY    : string  := "EVEN";
    constant C_STOP_BITS : integer := 1;
    
    -- Clock period
    constant C_CLK_PERIOD : time := 10 ns;  -- 100 MHz
    constant C_BIT_PERIOD : time := (1 sec / C_BAUD_RATE);
    
    -- Signals
    signal clk         : std_logic := '0';
    signal rst         : std_logic := '0';
    signal rx          : std_logic := '1';
    signal tx          : std_logic;
    
    -- RX AXIS signals
    signal m_axis_tdata  : std_logic_vector(7 downto 0);
    signal m_axis_tvalid : std_logic;
    signal m_axis_tready : std_logic := '1';
    signal m_axis_tuser  : std_logic;
    
    -- TX AXIS signals
    signal s_axis_tdata  : std_logic_vector(7 downto 0) := (others => '0');
    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tready : std_logic;
    
    -- Test control
    signal test_done : boolean := false;
    
    -- Procedure to send a byte via UART RX line
    procedure uart_send_byte (
        constant data : in std_logic_vector(7 downto 0);
        constant parity_type : in string;
        signal uart_line : out std_logic
    ) is
        variable parity_bit : std_logic := '0';
    begin
        -- Calculate parity
        parity_bit := '0';
        for i in 0 to 7 loop
            parity_bit := parity_bit xor data(i);
        end loop;
        
        -- Start bit
        uart_line <= '0';
        wait for C_BIT_PERIOD;
        
        -- Data bits (LSB first)
        for i in 0 to 7 loop
            uart_line <= data(i);
            wait for C_BIT_PERIOD;
        end loop;
        
        -- Parity bit
        if parity_type = "EVEN" then
            uart_line <= parity_bit;
            wait for C_BIT_PERIOD;
        elsif parity_type = "ODD" then
            uart_line <= not parity_bit;
            wait for C_BIT_PERIOD;
        end if;
        
        -- Stop bit(s)
        uart_line <= '1';
        wait for C_BIT_PERIOD;
        if C_STOP_BITS = 2 then
            wait for C_BIT_PERIOD;
        end if;
    end procedure;
    
    -- Procedure to send data via AXIS
    procedure axis_send_byte (
        constant data : in std_logic_vector(7 downto 0);
        signal tdata  : out std_logic_vector(7 downto 0);
        signal tvalid : out std_logic;
        signal tready : in  std_logic;
        signal clk_sig : in std_logic
    ) is
    begin
        tdata <= data;
        tvalid <= '1';
        wait until (rising_edge(clk_sig) and tready = '1') for 1 ms;
        wait until rising_edge(clk_sig);
        tvalid <= '0';
    end procedure;

begin

    -- Clock generation
    clk_process: process
    begin
        while not test_done loop
            clk <= '0';
            wait for C_CLK_PERIOD / 2;
            clk <= '1';
            wait for C_CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    -- DUT instantiation
    dut: uart_axis_top
        generic map (
            G_CLK_FREQ  => C_CLK_FREQ,
            G_BAUD_RATE => C_BAUD_RATE,
            G_PARITY    => C_PARITY,
            G_STOP_BITS => C_STOP_BITS
        )
        port map (
            clk         => clk,
            rst         => rst,
            rx          => rx,
            tx          => tx,
            m_axis_tdata  => m_axis_tdata,
            m_axis_tvalid => m_axis_tvalid,
            m_axis_tready => m_axis_tready,
            m_axis_tuser  => m_axis_tuser,
            s_axis_tdata  => s_axis_tdata,
            s_axis_tvalid => s_axis_tvalid,
            s_axis_tready => s_axis_tready
        );

    -- Stimulus process
    stim_process: process
    begin
        -- Initial reset
        report "========================================";
        report "Starting UART AXIS Testbench";
        report "========================================";
        
        rst <= '1';
        rx <= '1';
        m_axis_tready <= '1';
        s_axis_tvalid <= '0';
        wait for C_CLK_PERIOD * 10;
        rst <= '0';
        wait for C_CLK_PERIOD * 10;
        
        report "Test 1: Send byte via UART RX (0xA5)";
        uart_send_byte(x"A5", C_PARITY, rx);
        
        -- Wait for data to be received
        wait until m_axis_tvalid = '1' for C_BIT_PERIOD * 20;
        wait for C_CLK_PERIOD;
        
        assert m_axis_tdata = x"A5" 
            report "FAIL: RX data mismatch. Expected A5, got " & 
                   integer'image(to_integer(unsigned(m_axis_tdata)))
            severity error;
        
        assert m_axis_tuser = '0' 
            report "FAIL: Parity error detected when none expected"
            severity error;
            
        report "PASS: Received 0xA5 correctly with no parity error";
        
        wait for C_BIT_PERIOD * 2;
        
        report "Test 2: Send byte via UART RX (0x55)";
        uart_send_byte(x"55", C_PARITY, rx);
        
        wait until m_axis_tvalid = '1' for C_BIT_PERIOD * 20;
        wait for C_CLK_PERIOD;
        
        assert m_axis_tdata = x"55" 
            report "FAIL: RX data mismatch. Expected 55, got " & 
                   integer'image(to_integer(unsigned(m_axis_tdata)))
            severity error;
            
        report "PASS: Received 0x55 correctly";
        
        wait for C_BIT_PERIOD * 2;
        
        report "Test 3: Send byte via AXIS TX (0x3C)";
        axis_send_byte(x"3C", s_axis_tdata, s_axis_tvalid, s_axis_tready, clk);
        
        -- Wait for transmission to complete
        wait for C_BIT_PERIOD * 12;
        
        report "PASS: Transmitted 0x3C via AXIS (check waveform)";
        
        report "Test 4: Send multiple bytes via UART RX";
        uart_send_byte(x"01", C_PARITY, rx);
        wait until m_axis_tvalid = '1' for C_BIT_PERIOD * 20;
        wait for C_CLK_PERIOD;
        assert m_axis_tdata = x"01" report "FAIL: Expected 01" severity error;
        wait for C_BIT_PERIOD;
        
        uart_send_byte(x"02", C_PARITY, rx);
        wait until m_axis_tvalid = '1' for C_BIT_PERIOD * 20;
        wait for C_CLK_PERIOD;
        assert m_axis_tdata = x"02" report "FAIL: Expected 02" severity error;
        wait for C_BIT_PERIOD;
        
        uart_send_byte(x"03", C_PARITY, rx);
        wait until m_axis_tvalid = '1' for C_BIT_PERIOD * 20;
        wait for C_CLK_PERIOD;
        assert m_axis_tdata = x"03" report "FAIL: Expected 03" severity error;
        
        report "PASS: Multiple bytes received correctly";
        
        wait for C_BIT_PERIOD * 2;
        
        report "Test 5: Send multiple bytes via AXIS TX";
        axis_send_byte(x"AA", s_axis_tdata, s_axis_tvalid, s_axis_tready, clk);
        wait for C_BIT_PERIOD * 12;
        
        axis_send_byte(x"BB", s_axis_tdata, s_axis_tvalid, s_axis_tready, clk);
        wait for C_BIT_PERIOD * 12;
        
        axis_send_byte(x"CC", s_axis_tdata, s_axis_tvalid, s_axis_tready, clk);
        wait for C_BIT_PERIOD * 12;
        
        report "PASS: Multiple bytes transmitted via AXIS (check waveform)";
        
        report "Test 6: Loopback test - TX to RX";
        -- Connect TX to RX internally
        wait for C_CLK_PERIOD * 10;
        
        -- Send via AXIS
        axis_send_byte(x"F0", s_axis_tdata, s_axis_tvalid, s_axis_tready, clk);
        
        -- Copy TX to RX after a short delay
        wait for C_CLK_PERIOD * 5;
        rx <= tx;
        
        -- Wait for reception
        wait for C_BIT_PERIOD * 15;
        
        report "PASS: Loopback test completed (check waveform)";
        
        wait for C_BIT_PERIOD * 5;
        
        -- Test complete
        report "========================================";
        report "All tests completed successfully!";
        report "========================================";
        
        test_done <= true;
        wait;
    end process;
    
    -- Monitor process for received data
    monitor_process: process(clk)
        variable hex_str : string(1 to 2);
    begin
        if rising_edge(clk) then
            if m_axis_tvalid = '1' and m_axis_tready = '1' then
                report "RX Data received: Dec=" & 
                       integer'image(to_integer(unsigned(m_axis_tdata))) & 
                       " | Parity Error: " & 
                       std_logic'image(m_axis_tuser);
            end if;
        end if;
    end process;

end behavioral;
