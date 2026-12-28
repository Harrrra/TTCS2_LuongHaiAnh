library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity top_fft_vga_tb is
end top_fft_vga_tb;

architecture Behavioral of top_fft_vga_tb is
    signal clk           : std_logic := '0';
    signal btn_rst       : std_logic := '1';
    signal sw_test       : std_logic := '0';
    signal uart_rx_in    : std_logic := '1';

    signal vga_r         : std_logic_vector(3 downto 0);
    signal vga_g         : std_logic_vector(3 downto 0);
    signal vga_b         : std_logic_vector(3 downto 0);
    signal vga_hs        : std_logic;
    signal vga_vs        : std_logic;
    signal led           : std_logic_vector(3 downto 0);

    signal dbg_spec_we   : std_logic;
    signal dbg_spec_addr : std_logic_vector(8 downto 0);
    signal dbg_spec_din  : std_logic_vector(7 downto 0);

    type spec_arr_t is array (0 to 511) of integer;
    signal captured_spec : spec_arr_t := (others => 0);
    signal bins_written  : integer := 0;

    constant CLK_PERIOD : time := 10 ns;
    constant BIT_PERIOD : time := 1000 ns;

    procedure UART_TX_BYTE (
        constant data_in : in  std_logic_vector(7 downto 0);
        signal   tx_line : out std_logic
    ) is
    begin
        tx_line <= '0';
        wait for BIT_PERIOD;
        for i in 0 to 7 loop
            tx_line <= data_in(i);
            wait for BIT_PERIOD;
        end loop;
        tx_line <= '1';
        wait for BIT_PERIOD;
    end procedure;
begin

    uut: entity work.top_fft_vga
        generic map (
            SIM_MODE => true
        )
        port map (
            clk           => clk,
            btn_rst       => btn_rst,
            sw_test       => sw_test,
            uart_rx_in    => uart_rx_in,
            vga_r         => vga_r,
            vga_g         => vga_g,
            vga_b         => vga_b,
            vga_hs        => vga_hs,
            vga_vs        => vga_vs,
            led           => led,
            dbg_spec_we   => dbg_spec_we,
            dbg_spec_addr => dbg_spec_addr,
            dbg_spec_din  => dbg_spec_din
        );

    clk <= not clk after CLK_PERIOD / 2;


    capture_proc : process(clk)
        variable idx : integer;
        variable val : integer;
    begin
        if rising_edge(clk) then
            if btn_rst = '1' then
                captured_spec <= (others => 0);
                bins_written  <= 0;
            elsif dbg_spec_we = '1' then
                idx := to_integer(unsigned(dbg_spec_addr));
                val := to_integer(unsigned(dbg_spec_din));
                captured_spec(idx) <= val;
                bins_written       <= bins_written + 1;
            end if;
        end if;
    end process;

 
    stim_proc : process
    begin
  
        btn_rst <= '1';
        sw_test <= '0';
        wait for 200 ns;
        btn_rst <= '0';

        sw_test <= '1';
        wait for 32 us;
        sw_test <= '0';

        UART_TX_BYTE(x"55", uart_rx_in);

        wait for 60 us;

        report "=========================================================" severity note;
        report "TONG SO VACH PHO DA GHI VAO RAM: " & integer'image(bins_written) & " / 512" severity note;
        report "DINH 1 (1000 Hz - Bin 32)  : h_val = " & integer'image(captured_spec(32))  & " (Ky vong ~ 245..255)" severity note;
        report "DINH 2 (4000 Hz - Bin 128) : h_val = " & integer'image(captured_spec(128)) & " (Ky vong ~ 220..240)" severity note;
        report "NHIEU NEN (Bin 64 - 2000Hz): h_val = " & integer'image(captured_spec(64))  & " (Ky vong = 0)" severity note;

        if bins_written >= 512 and captured_spec(32) > 200 and captured_spec(128) > 180 and captured_spec(64) = 0 then
            report ">>> PASS 100% <<<" severity note;
        else
            report ">>>  KIEM TRA IP FFT <<<" severity warning;
        end if;
        report "=========================================================" severity note;

        wait;
    end process;
end Behavioral;