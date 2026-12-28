library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_rx is
    Generic (
        CLK_FREQ  : integer := 100_000_000;
        BAUD_RATE : integer := 1_000_000
    );
    Port (
        clk        : in  STD_LOGIC;
        rst        : in  STD_LOGIC;
        rx         : in  STD_LOGIC;
        data_out   : out STD_LOGIC_VECTOR (7 downto 0);
        data_valid : out STD_LOGIC;
        frame_sync : out STD_LOGIC  
    );
end uart_rx;

architecture Behavioral of uart_rx is
    constant CLKS_PER_BIT : integer := CLK_FREQ / BAUD_RATE; 
    constant IDLE_TIMEOUT : integer := CLK_FREQ / 200;       

    type state_type is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
    signal state : state_type := IDLE;

    signal rx_sync1, rx_sync2 : std_logic := '1';
    signal clk_cnt  : integer range 0 to CLKS_PER_BIT := 0;
    signal bit_idx  : integer range 0 to 7 := 0;
    signal rx_byte  : std_logic_vector(7 downto 0) := (others => '0');
    signal idle_cnt : integer range 0 to IDLE_TIMEOUT := 0;
    signal synced   : std_logic := '0';
begin

    process(clk)
    begin
        if rising_edge(clk) then
            rx_sync1 <= rx;
            rx_sync2 <= rx_sync1;
        end if;
    end process;

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state      <= IDLE;
                clk_cnt    <= 0;
                bit_idx    <= 0;
                data_valid <= '0';
                frame_sync <= '0';
                idle_cnt   <= 0;
                synced     <= '0';
            else
                data_valid <= '0';
                frame_sync <= '0';

                case state is
                    when IDLE =>
                        clk_cnt <= 0;
                        bit_idx <= 0;
                        if rx_sync2 = '0' then
                            state    <= START_BIT;
                            idle_cnt <= 0;
                        else
                            if idle_cnt < IDLE_TIMEOUT then
                                idle_cnt <= idle_cnt + 1;
                            elsif synced = '0' then
                                frame_sync <= '1';
                                synced     <= '1';
                            end if;
                        end if;

                    when START_BIT =>
                        synced <= '0';
                        if clk_cnt = (CLKS_PER_BIT / 2) - 1 then
                            if rx_sync2 = '0' then
                                clk_cnt <= 0;
                                state   <= DATA_BITS;
                            else
                                state <= IDLE;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when DATA_BITS =>
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt          <= 0;
                            rx_byte(bit_idx) <= rx_sync2;
                            if bit_idx = 7 then
                                bit_idx <= 0;
                                state   <= STOP_BIT;
                            else
                                bit_idx <= bit_idx + 1;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when STOP_BIT =>
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            data_out   <= rx_byte;
                            data_valid <= '1';
                            clk_cnt    <= 0;
                            state      <= IDLE;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end Behavioral;
