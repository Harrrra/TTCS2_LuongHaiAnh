library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity mag_log_mapper is
    Generic (
        L_FLOOR : integer := 125
    );
    Port (
        clk       : in  STD_LOGIC;
        rst       : in  STD_LOGIC;
        in_valid  : in  STD_LOGIC;
        xk_re     : in  STD_LOGIC_VECTOR (26 downto 0);
        xk_im     : in  STD_LOGIC_VECTOR (26 downto 0);
        xk_index  : in  STD_LOGIC_VECTOR (9 downto 0);
        out_valid : out STD_LOGIC;
        bin_idx   : out STD_LOGIC_VECTOR (8 downto 0);
        h_val     : out STD_LOGIC_VECTOR (7 downto 0)
    );
end mag_log_mapper;

architecture Behavioral of mag_log_mapper is
    signal abs_re, abs_im : unsigned(26 downto 0) := (others => '0');
    signal v1, v2         : std_logic := '0';
    signal idx1, idx2     : std_logic_vector(9 downto 0) := (others => '0');
    signal bin_cnt        : unsigned(9 downto 0) := (others => '0');
    signal mag            : unsigned(27 downto 0) := (others => '0');
begin
    process(clk)
        variable re_s, im_s : signed(26 downto 0);
        variable mx, mn     : unsigned(26 downto 0);
        variable p_pos      : integer range 0 to 27;
        variable frac4      : unsigned(3 downto 0);
        variable l_val      : integer;
        variable h_tmp      : integer;
        variable shifted    : unsigned(27 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' then
                v1        <= '0';
                v2        <= '0';
                bin_cnt   <= (others => '0');
                out_valid <= '0';
                bin_idx   <= (others => '0');
                h_val     <= (others => '0');
            else
                
                v1   <= in_valid;
                idx1 <= std_logic_vector(bin_cnt);
                if in_valid = '1' then
                    if bin_cnt = 1023 then
                        bin_cnt <= (others => '0');
                    else
                        bin_cnt <= bin_cnt + 1;
                    end if;
                end if;

                re_s := signed(xk_re);
                im_s := signed(xk_im);
                if re_s < 0 then abs_re <= unsigned(-re_s); else abs_re <= unsigned(re_s); end if;
                if im_s < 0 then abs_im <= unsigned(-im_s); else abs_im <= unsigned(im_s); end if;

              
                v2   <= v1;
                idx2 <= idx1;
                if abs_re >= abs_im then mx := abs_re; mn := abs_im; else mx := abs_im; mn := abs_re; end if;
                mag <= resize(mx, 28) + resize(shift_right(mn, 2), 28) + resize(shift_right(mn, 3), 28);

                
                p_pos := 0;
                for i in 27 downto 0 loop
                    if mag(i) = '1' then
                        p_pos := i;
                        exit;
                    end if;
                end loop;

                if mag = 0 then
                    l_val := 0;
                else
                    shifted := shift_left(mag, 27 - p_pos);
                    frac4   := shifted(26 downto 23);
                    l_val   := p_pos * 16 + to_integer(frac4);
                end if;

                h_tmp := l_val - L_FLOOR;
                if h_tmp < 0 then h_tmp := 0; elsif h_tmp > 255 then h_tmp := 255; end if;

                if v2 = '1' and idx2(9) = '0' then
                    out_valid <= '1';
                    bin_idx   <= idx2(8 downto 0);
                    h_val     <= std_logic_vector(to_unsigned(h_tmp, 8));
                else
                    out_valid <= '0';
                end if;
            end if;
        end if;
    end process;
end Behavioral;