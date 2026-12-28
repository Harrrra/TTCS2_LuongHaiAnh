library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use IEEE.MATH_REAL.ALL;

-- Top-Level Entity: Real-Time Audio FFT Spectrum Analyzer with VGA Output
-- Target: Digilent Arty A7-100T / A7-35T
-- Required Xilinx IP: xfft_0 (1024-pt, Pipelined Streaming I/O, Fixed Point, Unscaled, 16-bit input, Natural Order, Real Time, XK_INDEX)
entity top_fft_vga is
    Generic (
        SIM_MODE : boolean := false 
    );
    Port (
        clk           : in  STD_LOGIC; 
        btn_rst       : in  STD_LOGIC; 
        sw_test       : in  STD_LOGIC; 
        uart_rx_in    : in  STD_LOGIC; 
       
        vga_r         : out STD_LOGIC_VECTOR (3 downto 0);
        vga_g         : out STD_LOGIC_VECTOR (3 downto 0);
        vga_b         : out STD_LOGIC_VECTOR (3 downto 0);
        vga_hs        : out STD_LOGIC;
        vga_vs        : out STD_LOGIC;
        led           : out STD_LOGIC_VECTOR (3 downto 0);
       
        dbg_spec_we   : out STD_LOGIC;
        dbg_spec_addr : out STD_LOGIC_VECTOR (8 downto 0);
        dbg_spec_din  : out STD_LOGIC_VECTOR (7 downto 0)
    );
end top_fft_vga;

architecture Behavioral of top_fft_vga is

    type sample_ram_t is array (0 to 1023) of std_logic_vector(7 downto 0);
    signal sample_ram : sample_ram_t := (others => x"80");

    signal rx_byte       : std_logic_vector(7 downto 0);
    signal rx_valid      : std_logic;
    signal frame_sync    : std_logic;
    signal wr_ptr        : unsigned(9 downto 0) := (others => '0');
    signal start_fft     : std_logic := '0';
    signal sim_done      : std_logic := '0';


    type feed_state_t is (F_IDLE, F_CONFIG, F_READ, F_SEND);
    signal f_state       : feed_state_t := F_IDLE;
    signal rd_ptr        : unsigned(9 downto 0) := (others => '0');
    signal sample_reg    : std_logic_vector(7 downto 0) := x"80";
    signal hann_coeff    : std_logic_vector(15 downto 0);


    signal cfg_tdata     : std_logic_vector(7 downto 0) := x"01"; -- FWD = 1
    signal cfg_tvalid    : std_logic := '1';
    signal cfg_tready    : std_logic;

    signal s_axis_tdata  : std_logic_vector(31 downto 0) := (others => '0');
    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tready : std_logic;
    signal s_axis_tlast  : std_logic := '0';

    signal m_axis_tdata  : std_logic_vector(63 downto 0);
    signal m_axis_tuser  : std_logic_vector(15 downto 0);
    signal m_axis_tvalid : std_logic;
    signal m_axis_tlast  : std_logic;


    signal spec_we       : std_logic;
    signal spec_addr     : std_logic_vector(8 downto 0);
    signal spec_din      : std_logic_vector(7 downto 0);

    signal vga_r_spec, vga_g_spec, vga_b_spec : std_logic_vector(3 downto 0);
    signal vga_hs_spec, vga_vs_spec           : std_logic;

    signal bar_cnt       : unsigned(1 downto 0) := "00";
    signal bar_h         : integer range 0 to 799 := 0;
    signal bar_v         : integer range 0 to 524 := 0;
    signal vga_r_bar, vga_g_bar, vga_b_bar : std_logic_vector(3 downto 0);
    signal vga_hs_bar, vga_vs_bar          : std_logic;

    signal led0_cnt, led1_cnt, led2_cnt, led3_cnt : unsigned(22 downto 0) := (others => '0');

    component xfft_0
        port (
            aclk                    : in  std_logic;
            s_axis_config_tdata     : in  std_logic_vector(7 downto 0);
            s_axis_config_tvalid    : in  std_logic;
            s_axis_config_tready    : out std_logic;
            s_axis_data_tdata       : in  std_logic_vector(31 downto 0);
            s_axis_data_tvalid      : in  std_logic;
            s_axis_data_tready      : out std_logic;
            s_axis_data_tlast       : in  std_logic;
            m_axis_data_tdata       : out std_logic_vector(63 downto 0);
            m_axis_data_tuser       : out std_logic_vector(15 downto 0);
            m_axis_data_tvalid      : out std_logic;
            m_axis_data_tlast       : out std_logic;
            event_frame_started         : out std_logic;
            event_tlast_unexpected      : out std_logic;
            event_tlast_missing         : out std_logic;
            event_data_in_channel_halt  : out std_logic
        );
    end component;
begin

    u_uart: entity work.uart_rx
        port map (
            clk        => clk,
            rst        => btn_rst,
            rx         => uart_rx_in,
            data_out   => rx_byte,
            data_valid => rx_valid,
            frame_sync => frame_sync
        );


    process(clk)
        variable s_real : real;
        variable s_int  : integer;
    begin
        if rising_edge(clk) then
            if btn_rst = '1' then
                wr_ptr    <= (others => '0');
                start_fft <= '0';
                sim_done  <= '0';
            else
                start_fft <= '0';
                if SIM_MODE then
                    
                    if sim_done = '0' then
                        s_real := 0.70 * sin(2.0 * MATH_PI * 1000.0 * real(to_integer(wr_ptr)) / 32000.0)
                                + 0.25 * sin(2.0 * MATH_PI * 4000.0 * real(to_integer(wr_ptr)) / 32000.0);
                        s_int  := integer(round(127.0 * s_real)) + 128;
                        if s_int > 255 then s_int := 255; elsif s_int < 0 then s_int := 0; end if;
                        sample_ram(to_integer(wr_ptr)) <= std_logic_vector(to_unsigned(s_int, 8));

                        if wr_ptr = 1023 then
                            wr_ptr    <= (others => '0');
                            start_fft <= '1';
                            sim_done  <= '1';
                        else
                            wr_ptr <= wr_ptr + 1;
                        end if;
                    end if;
                else
                    
                    if frame_sync = '1' then
                        wr_ptr <= (others => '0');
                    elsif rx_valid = '1' then
                        sample_ram(to_integer(wr_ptr)) <= rx_byte;
                        if wr_ptr = 1023 then
                            wr_ptr    <= (others => '0');
                            start_fft <= '1';
                        else
                            wr_ptr <= wr_ptr + 1;
                        end if;
                    end if;
                end if;
            end if;
        end if;
    end process;


    u_hann: entity work.hann_rom
        port map (
            clk  => clk,
            addr => std_logic_vector(rd_ptr),
            dout => hann_coeff
        );

 
    process(clk)
        variable signed_s : signed(8 downto 0);
        variable prod     : signed(25 downto 0);
        variable xw_16    : signed(15 downto 0);
    begin
        if rising_edge(clk) then
            if btn_rst = '1' then
                f_state       <= F_IDLE;
                cfg_tvalid    <= '1';
                s_axis_tvalid <= '0';
                s_axis_tlast  <= '0';
                rd_ptr        <= (others => '0');
            else
                if cfg_tvalid = '1' and cfg_tready = '1' then
                    cfg_tvalid <= '0';
                end if;

                case f_state is
                    when F_CONFIG =>
                        f_state <= F_IDLE;

                    when F_IDLE =>
                        s_axis_tvalid <= '0';
                        s_axis_tlast  <= '0';
                        rd_ptr        <= (others => '0');
                        if start_fft = '1' then
                            
                            sample_reg <= sample_ram(0);
                            rd_ptr     <= to_unsigned(1, 10);
                            f_state    <= F_SEND;
                        end if;

                    when F_READ =>
                        f_state <= F_SEND;

                    when F_SEND =>
                        
                        signed_s := signed('0' & sample_reg) - to_signed(128, 9);
                        prod     := signed_s * signed('0' & hann_coeff);
                        xw_16    := resize(shift_right(prod, 9), 16);

                        s_axis_tdata  <= x"0000" & std_logic_vector(xw_16);
                        s_axis_tvalid <= '1';

                        if rd_ptr = 0 then
                            
                            s_axis_tlast <= '1';
                            f_state      <= F_IDLE;
                        else
                            s_axis_tlast <= '0';
                            
                            sample_reg   <= sample_ram(to_integer(rd_ptr));
                            if rd_ptr = 1023 then
                                rd_ptr <= (others => '0');
                            else
                                rd_ptr <= rd_ptr + 1;
                            end if;
                        end if;
                end case;
            end if;
        end if;
    end process;

    u_fft: xfft_0
        port map (
            aclk                   => clk,
            s_axis_config_tdata    => cfg_tdata,
            s_axis_config_tvalid   => cfg_tvalid,
            s_axis_config_tready   => cfg_tready,
            s_axis_data_tdata      => s_axis_tdata,
            s_axis_data_tvalid     => s_axis_tvalid,
            s_axis_data_tready     => s_axis_tready,
            s_axis_data_tlast      => s_axis_tlast,
            m_axis_data_tdata      => m_axis_tdata,
            m_axis_data_tuser      => m_axis_tuser,
            m_axis_data_tvalid     => m_axis_tvalid,
            m_axis_data_tlast      => m_axis_tlast,
            event_frame_started        => open,
            event_tlast_unexpected     => open,
            event_tlast_missing        => open,
            event_data_in_channel_halt => open
        );


    u_maglog: entity work.mag_log_mapper
        port map (
            clk       => clk,
            rst       => btn_rst,
            in_valid  => m_axis_tvalid,
            xk_re     => m_axis_tdata(26 downto 0),
            xk_im     => m_axis_tdata(58 downto 32),
            xk_index  => m_axis_tuser(9 downto 0),
            out_valid => spec_we,
            bin_idx   => spec_addr,
            h_val     => spec_din
        );


    u_vga: entity work.vga_spectrum
        port map (
            clk       => clk,
            rst       => btn_rst,
            spec_we   => spec_we,
            spec_addr => spec_addr,
            spec_din  => spec_din,
            vga_r     => vga_r_spec,
            vga_g     => vga_g_spec,
            vga_b     => vga_b_spec,
            vga_hs    => vga_hs_spec,
            vga_vs    => vga_vs_spec
        );


    process(clk)
    begin
        if rising_edge(clk) then
            bar_cnt <= bar_cnt + 1;
            if bar_cnt = "11" then
                if bar_h = 799 then
                    bar_h <= 0;
                    if bar_v = 524 then bar_v <= 0; else bar_v <= bar_v + 1; end if;
                else
                    bar_h <= bar_h + 1;
                end if;
                if (bar_h >= 656) and (bar_h < 752) then vga_hs_bar <= '0'; else vga_hs_bar <= '1'; end if;
                if (bar_v >= 490) and (bar_v < 492) then vga_vs_bar <= '0'; else vga_vs_bar <= '1'; end if;

                if (bar_h < 640) and (bar_v < 480) then
                    if bar_h < 128 then
                        vga_r_bar <= "1111"; vga_g_bar <= "1111"; vga_b_bar <= "1111"; -- White
                    elsif bar_h < 256 then
                        vga_r_bar <= "1111"; vga_g_bar <= "0000"; vga_b_bar <= "0000"; -- Red
                    elsif bar_h < 384 then
                        vga_r_bar <= "0000"; vga_g_bar <= "1111"; vga_b_bar <= "0000"; -- Green
                    elsif bar_h < 512 then
                        vga_r_bar <= "0000"; vga_g_bar <= "0000"; vga_b_bar <= "1111"; -- Blue
                    else
                        vga_r_bar <= "1111"; vga_g_bar <= "1111"; vga_b_bar <= "0000"; -- Yellow
                    end if;
                else
                    vga_r_bar <= "0000"; vga_g_bar <= "0000"; vga_b_bar <= "0000";
                end if;
            end if;
        end if;
    end process;

    
    vga_r  <= vga_r_bar  when sw_test = '1' else vga_r_spec;
    vga_g  <= vga_g_bar  when sw_test = '1' else vga_g_spec;
    vga_b  <= vga_b_bar  when sw_test = '1' else vga_b_spec;
    vga_hs <= vga_hs_bar when sw_test = '1' else vga_hs_spec;
    vga_vs <= vga_vs_bar when sw_test = '1' else vga_vs_spec;

    
    process(clk)
    begin
        if rising_edge(clk) then
            if uart_rx_in = '0' then led0_cnt <= to_unsigned(5_000_000, 23); elsif led0_cnt > 0 then led0_cnt <= led0_cnt - 1; end if;
            if rx_valid = '1'   then led1_cnt <= to_unsigned(5_000_000, 23); elsif led1_cnt > 0 then led1_cnt <= led1_cnt - 1; end if;
            if start_fft = '1'  then led2_cnt <= to_unsigned(5_000_000, 23); elsif led2_cnt > 0 then led2_cnt <= led2_cnt - 1; end if;
            if spec_we = '1'    then led3_cnt <= to_unsigned(5_000_000, 23); elsif led3_cnt > 0 then led3_cnt <= led3_cnt - 1; end if;
        end if;
    end process;

    led(0) <= '1' when led0_cnt > 0 else '0';
    led(1) <= '1' when led1_cnt > 0 else '0';
    led(2) <= '1' when led2_cnt > 0 else '0';
    led(3) <= '1' when led3_cnt > 0 else '0';

    dbg_spec_we   <= spec_we;
    dbg_spec_addr <= spec_addr;
    dbg_spec_din  <= spec_din;
end Behavioral;