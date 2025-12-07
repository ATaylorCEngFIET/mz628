--------------------------------------------------------------------------------
-- UART to AXIS Top Level Module
-- Combines UART TX and RX with AXIS interfaces
-- Configurable baud rate, parity, and stop bits
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_axis_top is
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
        tx          : out std_logic;
        
        -- RX AXIS output interface (received data)
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tuser  : out std_logic;  -- Parity error indicator
        
        -- TX AXIS input interface (data to transmit)
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic
    );
end uart_axis_top;

architecture rtl of uart_axis_top is

    component uart_rx is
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
            m_axis_tdata  : out std_logic_vector(7 downto 0);
            m_axis_tvalid : out std_logic;
            m_axis_tready : in  std_logic;
            m_axis_tuser  : out std_logic
        );
    end component;

    component uart_tx is
        generic (
            G_CLK_FREQ  : integer := 100_000_000;
            G_BAUD_RATE : integer := 115200;
            G_PARITY    : string  := "NONE";
            G_STOP_BITS : integer := 1
        );
        port (
            clk         : in  std_logic;
            rst         : in  std_logic;
            tx          : out std_logic;
            s_axis_tdata  : in  std_logic_vector(7 downto 0);
            s_axis_tvalid : in  std_logic;
            s_axis_tready : out std_logic
        );
    end component;

begin

    -- UART RX instance
    uart_rx_inst : uart_rx
        generic map (
            G_CLK_FREQ  => G_CLK_FREQ,
            G_BAUD_RATE => G_BAUD_RATE,
            G_PARITY    => G_PARITY,
            G_STOP_BITS => G_STOP_BITS
        )
        port map (
            clk         => clk,
            rst         => rst,
            rx          => rx,
            m_axis_tdata  => m_axis_tdata,
            m_axis_tvalid => m_axis_tvalid,
            m_axis_tready => m_axis_tready,
            m_axis_tuser  => m_axis_tuser
        );

    -- UART TX instance
    uart_tx_inst : uart_tx
        generic map (
            G_CLK_FREQ  => G_CLK_FREQ,
            G_BAUD_RATE => G_BAUD_RATE,
            G_PARITY    => G_PARITY,
            G_STOP_BITS => G_STOP_BITS
        )
        port map (
            clk         => clk,
            rst         => rst,
            tx          => tx,
            s_axis_tdata  => s_axis_tdata,
            s_axis_tvalid => s_axis_tvalid,
            s_axis_tready => s_axis_tready
        );

end rtl;
