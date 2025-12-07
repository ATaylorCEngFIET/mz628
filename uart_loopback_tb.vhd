--------------------------------------------------------------------------------
-- UART Loopback Testbench
-- Tests the loopback functionality
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_loopback_tb is
end uart_loopback_tb;

architecture behavioral of uart_loopback_tb is

    component uart_loopback is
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
            tx          : out std_logic
        );
    end component;

    -- Test configuration
    constant C_CLK_FREQ  : integer := 100_000_000;
    constant C_BAUD_RATE : integer := 115200;
    constant C_PARITY    : string  := "NONE";
    constant C_STOP_BITS : integer := 1;
    
    -- Clock period
    constant C_CLK_PERIOD : time := 10 ns;
    constant C_BIT_PERIOD : time := (1 sec / C_BAUD_RATE);
    
    -- Signals
    signal clk         : std_logic := '0';
    signal rst         : std_logic := '0';
    signal rx          : std_logic := '1';
    signal tx          : std_logic;
    
    signal test_done   : boolean := false;
    
    -- Procedure to send a byte via UART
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
    
    -- Procedure to receive a byte via UART
    procedure uart_receive_byte (
        signal uart_line : in std_logic;
        variable data : out std_logic_vector(7 downto 0);
        constant parity_type : in string
    ) is
        variable parity_bit : std_logic;
    begin
        -- Wait for start bit falling edge
        wait until uart_line = '0';
        
        -- Wait to middle of first data bit (1.5 bit periods from start edge)
        wait for C_BIT_PERIOD + (C_BIT_PERIOD / 2);
        
        -- Sample data bits (LSB first) at the middle of each bit
        for i in 0 to 7 loop
            data(i) := uart_line;
            if i < 7 then
                wait for C_BIT_PERIOD;
            end if;
        end loop;
        
        -- Sample parity bit if enabled
        if parity_type /= "NONE" then
            wait for C_BIT_PERIOD;
            parity_bit := uart_line;
        end if;
        
        -- Wait out remaining stop bits
        wait for C_BIT_PERIOD * 2;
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
    dut: uart_loopback
        generic map (
            G_CLK_FREQ  => C_CLK_FREQ,
            G_BAUD_RATE => C_BAUD_RATE,
            G_PARITY    => C_PARITY,
            G_STOP_BITS => C_STOP_BITS
        )
        port map (
            clk => clk,
            rst => rst,
            rx  => rx,
            tx  => tx
        );

    -- Stimulus and checking process
    stim_process: process
        variable received_data : std_logic_vector(7 downto 0);
    begin
        report "========================================";
        report "Starting UART Loopback Testbench";
        report "========================================";
        
        -- Reset
        rst <= '1';
        rx <= '1';
        wait for C_CLK_PERIOD * 10;
        rst <= '0';
        wait for C_CLK_PERIOD * 10;
        
        -- Test 1: Send 0xA5 and verify echo
        report "Test 1: Sending 0xA5, expecting echo back";
        uart_send_byte(x"A5", C_PARITY, rx);
        uart_receive_byte(tx, received_data, C_PARITY);
        
        assert received_data = x"A5"
            report "FAIL: Expected A5, got " & integer'image(to_integer(unsigned(received_data)))
            severity error;
        report "PASS: Received echo 0xA5 = " & integer'image(to_integer(unsigned(received_data)));
        
        wait for C_BIT_PERIOD * 2;
        
        -- Test 2: Send 0x55
        report "Test 2: Sending 0x55, expecting echo back";
        uart_send_byte(x"55", C_PARITY, rx);
        uart_receive_byte(tx, received_data, C_PARITY);
        
        assert received_data = x"55"
            report "FAIL: Expected 55, got " & integer'image(to_integer(unsigned(received_data)))
            severity error;
        report "PASS: Received echo 0x55 = " & integer'image(to_integer(unsigned(received_data)));
        
        wait for C_BIT_PERIOD * 2;
        
        -- Test 3: Send sequence
        report "Test 3: Sending sequence 0x01, 0x02, 0x03";
        
        uart_send_byte(x"01", C_PARITY, rx);
        uart_receive_byte(tx, received_data, C_PARITY);
        assert received_data = x"01" report "FAIL: Expected 01" severity error;
        report "PASS: Echo 0x01 = " & integer'image(to_integer(unsigned(received_data)));
        wait for C_BIT_PERIOD;
        
        uart_send_byte(x"02", C_PARITY, rx);
        uart_receive_byte(tx, received_data, C_PARITY);
        assert received_data = x"02" report "FAIL: Expected 02" severity error;
        report "PASS: Echo 0x02 = " & integer'image(to_integer(unsigned(received_data)));
        wait for C_BIT_PERIOD;
        
        uart_send_byte(x"03", C_PARITY, rx);
        uart_receive_byte(tx, received_data, C_PARITY);
        assert received_data = x"03" report "FAIL: Expected 03" severity error;
        report "PASS: Echo 0x03 = " & integer'image(to_integer(unsigned(received_data)));
        
        wait for C_BIT_PERIOD * 2;
        
        -- Test 4: Send message "HELLO"
        report "Test 4: Sending 'HELLO'";
        
        uart_send_byte(x"48", C_PARITY, rx);  -- 'H'
        uart_receive_byte(tx, received_data, C_PARITY);
        assert received_data = x"48" report "FAIL: Expected H" severity error;
        report "PASS: Echo 'H'";
        
        uart_send_byte(x"45", C_PARITY, rx);  -- 'E'
        uart_receive_byte(tx, received_data, C_PARITY);
        assert received_data = x"45" report "FAIL: Expected E" severity error;
        report "PASS: Echo 'E'";
        
        uart_send_byte(x"4C", C_PARITY, rx);  -- 'L'
        uart_receive_byte(tx, received_data, C_PARITY);
        assert received_data = x"4C" report "FAIL: Expected L" severity error;
        report "PASS: Echo 'L'";
        
        uart_send_byte(x"4C", C_PARITY, rx);  -- 'L'
        uart_receive_byte(tx, received_data, C_PARITY);
        assert received_data = x"4C" report "FAIL: Expected L" severity error;
        report "PASS: Echo 'L'";
        
        uart_send_byte(x"4F", C_PARITY, rx);  -- 'O'
        uart_receive_byte(tx, received_data, C_PARITY);
        assert received_data = x"4F" report "FAIL: Expected O" severity error;
        report "PASS: Echo 'O'";
        
        wait for C_BIT_PERIOD * 2;
        
        report "========================================";
        report "All loopback tests passed!";
        report "========================================";
        
        test_done <= true;
        wait;
    end process;

end behavioral;
