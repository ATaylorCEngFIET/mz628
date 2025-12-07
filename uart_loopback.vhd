--------------------------------------------------------------------------------
-- UART Loopback Design
-- Connects UART RX AXIS output directly to UART TX AXIS input
-- Echoes back any received data
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_loopback is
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
        
        -- UART physical interface
        rx          : in  std_logic;
        tx          : out std_logic
    );
end uart_loopback;

architecture rtl of uart_loopback is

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

    -- AXIS loopback signals
    signal axis_tdata  : std_logic_vector(7 downto 0);
    signal axis_tvalid : std_logic;
    signal axis_tready : std_logic;
    signal axis_tuser  : std_logic;
    
    signal rst_inv : std_logic;

begin
    rst_inv <= not rst;
    -- UART instance with loopback
    uart_inst : uart_axis_top
        generic map (
            G_CLK_FREQ  => G_CLK_FREQ,
            G_BAUD_RATE => G_BAUD_RATE,
            G_PARITY    => G_PARITY,
            G_STOP_BITS => G_STOP_BITS
        )
        port map (
            clk         => clk,
            rst         => rst_inv,
            rx          => rx,
            tx          => tx,
            -- RX AXIS output connected to TX AXIS input (loopback)
            m_axis_tdata  => axis_tdata,
            m_axis_tvalid => axis_tvalid,
            m_axis_tready => axis_tready,
            m_axis_tuser  => axis_tuser,
            -- TX AXIS input connected from RX AXIS output
            s_axis_tdata  => axis_tdata,
            s_axis_tvalid => axis_tvalid,
            s_axis_tready => axis_tready
        );

end rtl;
