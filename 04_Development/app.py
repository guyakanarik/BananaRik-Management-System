import streamlit as st
import pandas as pd
from contextlib import closing
from db import get_connection

st.set_page_config(
    page_title="BananaRik Management System",
    page_icon="🌿",
    layout="wide"
)

# Design
st.markdown("""
<style>

    .stApp {
        background-color: #F7F4ED;
    }

    [data-testid="stAppViewContainer"] {
        direction: rtl;
    }

    [data-testid="stSidebar"] {
        background-color: #E9DFD0;
        direction: rtl;
        text-align: right;
    }

    [data-testid="stMainBlockContainer"] {
        direction: rtl;
        text-align: right;
    }

    h1, h2, h3 {
        color: #594737 !important;
        text-align: right;
    }

    [data-testid="stWidgetLabel"] {
        direction: rtl;
        text-align: right;
        width: 100%;
    }

    input, textarea {
        direction: rtl;
        text-align: right !important;
    }

    [data-testid="stDateInput"] input,
    [data-testid="stNumberInput"] input,
    input[aria-label="מספר טלפון"] {
        direction: ltr;
        text-align: right !important;
    }

    [data-testid="stMetric"] {
        background-color: #FFFFFF;
        border: 1px solid #D9C8B3;
        border-radius: 12px;
        padding: 20px;
        direction: rtl;
        text-align: right;
    }

    [data-testid="stMetric"] * {
        color: #594737 !important;
        text-align: right;
    }

    [data-testid="stButton"],
    [data-testid="stFormSubmitButton"] {
        direction: rtl;
        text-align: right;
    }

    [data-testid="stDataFrame"] {
        direction: ltr;
    }
    [data-testid="stMarkdown"] p {
        direction: rtl;
        text-align: right !important;
    }

    [class*="st-key-cleaning_"] button {
        background-color: #4F7855 !important;
        border-color: #4F7855 !important;
        color: white !important;
    }

    [class*="st-key-cleaning_"] button:hover {
        background-color: #3C6142 !important;
    }
    [data-testid="stVegaLiteChart"],
    [data-testid="stVegaLiteChart"] * {
        direction: ltr !important;
    }

</style>
""", unsafe_allow_html=True)


# Database connection
def load_data(query):
    with closing(get_connection()) as connection:
        cursor = connection.cursor()
        cursor.execute(query)

        columns = [column[0] for column in cursor.description]
        rows = [tuple(row) for row in cursor.fetchall()]

        return pd.DataFrame(rows, columns=columns)
def show_table(df):

    display = df.copy()

    status_names = {
        "Pending": "ממתינה",
        "Confirmed": "מאושרת",
        "Completed": "הושלמה",
        "Cancelled": "מבוטלת"
    }

    if "status" in display.columns:
        display["status"] = display["status"].replace(status_names)

    display = display.rename(columns={
        "reservation_id": "מספר הזמנה",
        "customer_name": "שם הלקוח",
        "phone": "טלפון",
        "booking_date": "תאריך הזמנה",
        "check_in": "תאריך כניסה",
        "check_out": "תאריך יציאה",
        "total_nights": "מספר לילות",
        "total_price": "מחיר כולל",
        "status": "סטטוס",
        "marketing_source": "מקור שיווק",
        "total_paid": "סכום ששולם",
        "remaining_balance": "יתרה לתשלום",
        "cleaning_id": "מספר משימה",
        "cabin_name": "שם הבקתה",
        "scheduled_date": "תאריך ניקיון",
        "assigned_to": "אחראית לביצוע",
        "notes": "הערות",
        "category": "קטגוריה",
        "total_expenses": "סך ההוצאות",
        "total_reservations": "מספר הזמנות",
        "booking_value": "שווי הזמנות",
        "avg_booking_value": "שווי הזמנה ממוצע"
    })

    st.dataframe(display.iloc[:, ::-1], hide_index=True)

# Navigation
st.sidebar.title("🌿 BananaRik")
st.sidebar.caption("Management System")

page = st.sidebar.radio(
    "תפריט ניווט",
    [
        "סקירה כללית",
        "יומן תפוסה",
        "ניהול חסימות",
        "ניהול הזמנות",
        "בדיקת זמינות",
        "יצירת הזמנה",
        "ניהול לקוחות",
        "תשלומים ויתרות",
        "משימות ניקיון",
        "הוצאות",
                "ניהול מחירים",
        "מקורות שיווק"
    ]
)


# Overview
if page == "סקירה כללית":

    from datetime import date, timedelta
    from calendar import monthrange
    import altair as alt

    today = date.today()

    st.title("🌿 סקירה כללית")

    st.write(f"היום: {today.strftime('%d/%m/%Y')}")

    df = load_data("""
        SELECT *
        FROM dbo.vw_ReservationsOverview
        ORDER BY check_in
    """)

    df["check_in"] = pd.to_datetime(df["check_in"]).dt.date
    df["check_out"] = pd.to_datetime(df["check_out"]).dt.date

    cabins = load_data("""
        SELECT cabin_id
        FROM dbo.Cabins
        WHERE is_active = 1
    """)

    periods = load_data("""
        SELECT rc.cabin_id,
               r.check_in AS start_date,
               r.check_out AS end_date,
               r.status
        FROM dbo.ReservationCabins rc
        JOIN dbo.Reservations r
            ON rc.reservation_id = r.reservation_id
        WHERE r.status IN ('Pending', 'Confirmed', 'Completed')

        UNION ALL

        SELECT cabin_id, start_date, end_date,
               'Blocked' AS status
        FROM dbo.AvailabilityBlocks
    """)

    periods["start_date"] = pd.to_datetime(
        periods["start_date"]
    ).dt.date

    periods["end_date"] = pd.to_datetime(
        periods["end_date"]
    ).dt.date

    periods = periods[
        periods["cabin_id"].isin(cabins["cabin_id"])
    ]

    busy_today = periods[
        (periods["start_date"] <= today) &
        (periods["end_date"] > today)
    ]["cabin_id"].nunique()

    free_today = len(cabins) - busy_today

    cleaning = load_data("""
        SELECT *
        FROM dbo.vw_PendingCleaningTasks
    """)

    active = df[
        df["status"].isin(["Confirmed", "Completed"])
    ]

    arrivals = active[active["check_in"] == today]
    departures = active[active["check_out"] == today]

    st.subheader("ניהול יומיומי")

    col1, col2, col3, col4 = st.columns(4)

    col1.metric(
        "בקתות פנויות היום",
        f"{free_today}/{len(cabins)}"
    )

    col2.metric(
        "משימות ניקיון פתוחות",
        len(cleaning)
    )

    col3.metric("כניסות היום", len(arrivals))
    col4.metric("יציאות היום", len(departures))

    pending = int((df["status"] == "Pending").sum())

    if pending > 0:
        st.warning(f"יש {pending} הזמנות הממתינות לאישור")

    st.subheader("כניסות קרובות - 30 הימים הבאים")

    upcoming = df[
        (df["status"] == "Confirmed") &
        (df["check_in"] >= today) &
        (df["check_in"] < today + timedelta(days=30))
    ]

    if upcoming.empty:
        st.info("אין כניסות מתוכננות בתקופה הקרובה")

    else:
        show_table(upcoming[
            [
                "reservation_id",
                "customer_name",
                "check_in",
                "check_out"
            ]
        ])

    st.divider()

    st.subheader("תמונת מצב עסקית")

    balances = load_data("""
        SELECT *
        FROM dbo.vw_ReservationBalances
    """)

    remaining = balances["remaining_balance"].sum()

    cash = load_data("""
        SELECT
            CONVERT(char(7), payment_date, 120) AS month_key,
            N'תשלומים' AS kind,
            SUM(amount) AS amount
        FROM dbo.Payments
        GROUP BY CONVERT(char(7), payment_date, 120)

        UNION ALL

        SELECT
            CONVERT(char(7), expense_date, 120) AS month_key,
            N'הוצאות' AS kind,
            SUM(amount) AS amount
        FROM dbo.Expenses
        GROUP BY CONVERT(char(7), expense_date, 120)
    """)

    cash["amount"] = pd.to_numeric(cash["amount"])

    current_month = today.strftime("%Y-%m")

    payments_month = cash[
        (cash["month_key"] == current_month) &
        (cash["kind"] == "תשלומים")
    ]["amount"].sum()

    expenses_month = cash[
        (cash["month_key"] == current_month) &
        (cash["kind"] == "הוצאות")
    ]["amount"].sum()

    col1, col2, col3 = st.columns(3)

    col1.metric(
        "תשלומים שהתקבלו החודש",
        f"₪{payments_month:,.2f}"
    )

    col2.metric(
        "הוצאות החודש",
        f"₪{expenses_month:,.2f}"
    )

    col3.metric(
        "יתרות פתוחות לתשלום",
        f"₪{remaining:,.2f}"
    )

    st.subheader("תפוסת הזמנות בחודש הנוכחי")

    days = monthrange(today.year, today.month)[1]

    booked_nights = 0

    for day_number in range(1, days + 1):

        day = today.replace(day=day_number)

        booked = periods[
            (periods["start_date"] <= day) &
            (periods["end_date"] > day) &
            (periods["status"].isin(
                ["Confirmed", "Completed"]
            ))
        ]

        booked_nights += booked["cabin_id"].nunique()

    capacity = len(cabins) * days

    occupancy = booked_nights / capacity if capacity else 0

    st.metric("שיעור תפוסת הזמנות", f"{occupancy:.1%}")

    st.progress(float(occupancy))

    st.caption(
        "לילות שהוזמנו בהזמנות מאושרות או שהושלמו, "
        "מתוך כלל לילות הבקתות הפעילות בחודש."
    )

    st.subheader("תשלומים מול הוצאות")

    months = pd.date_range(
        end=pd.Timestamp(today.replace(day=1)),
        periods=6,
        freq="MS"
    ).strftime("%Y-%m")

    index = pd.MultiIndex.from_product(
        [months, ["תשלומים", "הוצאות"]],
        names=["month_key", "kind"]
    )

    chart_data = (
        cash.set_index(["month_key", "kind"])["amount"]
        .reindex(index, fill_value=0)
        .reset_index()
    )

    chart = alt.Chart(chart_data).mark_bar().encode(
        x=alt.X("month_key:N", title="חודש"),
        xOffset="kind:N",
        y=alt.Y("amount:Q", title="סכום בשקלים"),
        color=alt.Color(
            "kind:N",
            title=None,
            scale=alt.Scale(
                domain=["תשלומים", "הוצאות"],
                range=["#4F7855", "#9C8064"]
            )
        ),
        tooltip=[
            alt.Tooltip("month_key:N", title="חודש"),
            alt.Tooltip("kind:N", title="סוג"),
            alt.Tooltip("amount:Q", title="סכום", format=",.2f")
        ]
    ).properties(height=300)

    st.altair_chart(chart, use_container_width=True)

    st.caption(
        "תשלומים שנרשמו בפועל מול הוצאות מתועדות "
        "בששת החודשים האחרונים. לא חישוב רווח חשבונאי."
    )

    with st.expander("היסטוריית כל ההזמנות"):
        show_table(df)

# Occupancy Calendar
elif page == "יומן תפוסה":

    from datetime import date, timedelta
    from calendar import monthrange
    from html import escape

    st.title("יומן תפוסה")

    today = date.today()

    if "calendar_month" not in st.session_state:
        st.session_state["calendar_month"] = today.replace(day=1)

    month = st.session_state["calendar_month"]

    col1, col2, col3 = st.columns([1, 2, 1])

    if col1.button("חודש קודם"):
        month = (month - timedelta(days=1)).replace(day=1)

    if col3.button("חודש הבא"):
        month = (month + timedelta(days=32)).replace(day=1)
    if st.button("חזרה לחודש הנוכחי"):
        month = today.replace(day=1)
    st.session_state["calendar_month"] = month

    month_names = [
        "ינואר", "פברואר", "מרץ", "אפריל",
        "מאי", "יוני", "יולי", "אוגוסט",
        "ספטמבר", "אוקטובר", "נובמבר", "דצמבר"
    ]

    col2.subheader(
        f"{month_names[month.month - 1]} {month.year}"
    )

    cabins = load_data("""
        SELECT cabin_id, cabin_name
        FROM dbo.Cabins
        WHERE is_active = 1
        ORDER BY cabin_id
    """)

    periods = load_data("""
        SELECT rc.cabin_id,
               r.check_in AS start_date,
               r.check_out AS end_date,
               r.status
        FROM dbo.ReservationCabins rc
        JOIN dbo.Reservations r
            ON rc.reservation_id = r.reservation_id
        WHERE r.status IN ('Pending', 'Confirmed', 'Completed')

        UNION ALL

        SELECT cabin_id, start_date, end_date,
               'Blocked' AS status
        FROM dbo.AvailabilityBlocks
    """)

    periods["start_date"] = pd.to_datetime(
        periods["start_date"]
    ).dt.date

    periods["end_date"] = pd.to_datetime(
        periods["end_date"]
    ).dt.date

    colors = {
        "פנויה": "#DCEBDC",
        "תפוסה": "#F1CACA",
        "ממתינה": "#FFF0BF",
        "חסומה": "#DDDDDD"
    }

    st.markdown(
        "🟢 פנויה | 🔴 תפוסה | 🟡 ממתינה לאישור | ⚪ חסומה"
    )

    html = """
    <style>
    .occupancy-calendar {
        width: 100%;
        border-collapse: collapse;
        direction: rtl;
        text-align: center;
    }

    .occupancy-calendar td,
    .occupancy-calendar th {
        border: 1px solid #D9C8B3;
        padding: 12px;
        text-align: center;
        font-size: 16px;
    }

    .occupancy-calendar th {
        background-color: #E9DFD0;
        color: #594737;
    }
    </style>

    <table class="occupancy-calendar">
    <tr><th>תאריך</th><th>יום</th>
    """

    for cabin in cabins.itertuples():
        html += f"<th>{escape(str(cabin.cabin_name))}</th>"

    html += "</tr>"

    day_names = [
        "שני", "שלישי", "רביעי", "חמישי",
        "שישי", "שבת", "ראשון"
    ]

    days = monthrange(month.year, month.month)[1]

    for day_number in range(1, days + 1):

        day = month.replace(day=day_number)

        day_style = ""
        date_label = day.strftime("%d/%m")

        if day == today:
            day_style = "background-color:#594737;color:white;font-weight:bold;"
            date_label += " - היום"

        elif day.weekday() in (4, 5):
            day_style = "background-color:#E9DFD0;font-weight:bold;"

        html += (
            f'<tr><td style="{day_style}">{date_label}</td>'
            f'<td style="{day_style}">{day_names[day.weekday()]}</td>'
        )
        for cabin in cabins.itertuples():

            matches = periods[
                (periods["cabin_id"] == cabin.cabin_id) &
                (periods["start_date"] <= day) &
                (periods["end_date"] > day)
            ]

            statuses = matches["status"].tolist()

            if "Blocked" in statuses:
                status = "חסומה"

            elif "Confirmed" in statuses or "Completed" in statuses:
                status = "תפוסה"

            elif "Pending" in statuses:
                status = "ממתינה"

            else:
                status = "פנויה"

            html += (
                f'<td style="background-color:{colors[status]};'
                f'color:#594737;font-weight:bold;">'
                f'{status}</td>'
            )

        html += "</tr>"

    html += "</table>"

    st.markdown(html, unsafe_allow_html=True)
# Reservations
elif page == "ניהול הזמנות":

    import pyodbc

    st.title("ניהול הזמנות")

    if "reservation_message" in st.session_state:

        st.success(
            st.session_state.pop("reservation_message")
        )

    df = load_data("""
        SELECT *
        FROM dbo.vw_ReservationsOverview
        ORDER BY check_in
    """)

    balances = load_data("""
        SELECT *
        FROM dbo.vw_ReservationBalances
    """)

    st.subheader("עדכון סטטוס הזמנה")

    active = df[
        df["status"].isin(["Pending", "Confirmed"])
    ]

    status_names = {
        "Pending": "ממתינה לאישור",
        "Confirmed": "מאושרת"
    }

    if active.empty:

        st.info("אין הזמנות פעילות לעדכון")

    else:

        reservation_options = {
            int(row.reservation_id):
            f"{row.reservation_id} - {row.customer_name}"
            for row in active.itertuples()
        }

        reservation_id = st.selectbox(
            "בחירת הזמנה לעדכון",
            options=list(reservation_options.keys()),
            format_func=lambda x: reservation_options[x]
        )

        selected = active[
            active["reservation_id"] == reservation_id
        ].iloc[0]

        balance_row = balances[
            balances["reservation_id"] == reservation_id
        ]

        total_paid = (
            balance_row.iloc[0]["total_paid"]
            if not balance_row.empty
            else 0
        )

        col1, col2, col3 = st.columns(3)

        col1.metric(
            "סטטוס נוכחי",
            status_names[selected["status"]]
        )

        col2.metric(
            "מחיר ההזמנה",
            f"₪{selected['total_price']:,.2f}"
        )

        col3.metric(
            "סכום ששולם",
            f"₪{total_paid:,.2f}"
        )

           
        action_options = ["ביטול הזמנה", "שינוי תאריכים"]
        if selected["status"] == "Pending":
            action_options.insert(0, "אישור הזמנה")

        if selected["status"] == "Confirmed":
            action_options.insert(0, "השלמת הזמנה")

        action = st.radio(
            "בחירת פעולה",
            action_options,
            index=None,
            key=f"reservation_action_{reservation_id}_{selected['status']}"
        )

        can_submit = False

        if action == "אישור הזמנה":
            can_submit = True

        elif action == "ביטול הזמנה":

            st.warning(
                f"את עומדת לבטל את הזמנה מספר {reservation_id} "
                f"של {selected['customer_name']}. "
                "הביטול לא יבצע החזר כספי אוטומטי."
            )

            confirmation = st.text_input(
                f"לאישור הביטול, הקלידי {reservation_id}",
                key=f"cancel_number_{reservation_id}"
            )

            can_submit = (
                confirmation.strip() == str(reservation_id)
            )

        elif action == "השלמת הזמנה":

            checkout = pd.to_datetime(
                selected["check_out"]
            ).date()

            today = pd.Timestamp.today().date()

            remaining_balance = (
                float(selected["total_price"]) - float(total_paid)
            )

            if checkout > today:

                st.warning(
                    f"טרם הגיע תאריך יציאת האורחים: "
                    f"{checkout:%d/%m/%Y}"
                )

            else:

                if remaining_balance > 0:

                    st.warning(
                        f"נותרה יתרה לתשלום בסך "
                        f"₪{remaining_balance:,.2f}. "
                        "ניתן יהיה לקבל תשלום גם לאחר השלמת ההזמנה."
                    )

                else:
                    st.success("ההזמנה שולמה במלואה")

                can_submit = st.checkbox(
                    f"אני מאשרת שהאירוח בהזמנה מספר "
                    f"{reservation_id} הסתיים",
                    key=f"complete_confirm_{reservation_id}"
                )

        if action == "שינוי תאריכים":

            today = pd.Timestamp.today().date()

            old_start = pd.to_datetime(
                selected["check_in"]
            ).date()

            old_end = pd.to_datetime(
                selected["check_out"]
            ).date()

            if old_start <= today:

                st.warning("לא ניתן לשנות הזמנה שהאירוח שלה כבר התחיל")

            else:

                st.subheader("בחירת תאריכים חדשים")

                date_key = f"{reservation_id}_{old_start}_{old_end}"

                col1, col2 = st.columns(2)

                new_start = col1.date_input(
                    "תאריך כניסה חדש",
                    value=old_start,
                    min_value=today,
                    format="DD/MM/YYYY",
                    key=f"reschedule_start_{date_key}"
                )

                new_end = col2.date_input(
                    "תאריך יציאה חדש",
                    value=old_end,
                    min_value=today,
                    format="DD/MM/YYYY",
                    key=f"reschedule_end_{date_key}"
                )

                quote_key = (
                    reservation_id,
                    old_start,
                    old_end,
                    new_start,
                    new_end
                )

                def show_reschedule_error(error):

                    errors = {
                        "50070": "טווח תאריכים לא תקין",
                        "50074": "יש לבחור תאריכים שונים מהתאריכים הקיימים",
                        "50076": "הבקתה מוזמנת בתאריכים שנבחרו",
                        "50077": "הבקתה חסומה בתאריכים שנבחרו",
                        "50079": "לא נמצא מחיר לתאריכים שנבחרו",
                        "50080": "המחיר החדש נמוך מהסכום שכבר שולם",
                        "50081": "קיימת משימת ניקיון שאינה ניתנת לעדכון",
                        "50082": "הנתונים השתנו, יש לחשב מחדש"
                    }

                    for code, message in errors.items():

                        if code in str(error):
                            st.error(message)
                            return

                    st.error(f"לא ניתן לשנות את ההזמנה: {error}")

                if st.button(
                    "בדיקת זמינות וחישוב מחיר חדש"
                ):

                    st.session_state.pop("reschedule_quote", None)

                    try:

                        with closing(get_connection()) as connection:

                            connection.autocommit = True
                            cursor = connection.cursor()

                            cursor.execute("""
                                EXEC dbo.usp_RescheduleReservation
                                    @reservation_id=?,
                                    @check_in=?,
                                    @check_out=?,
                                    @save=0
                            """,
                                reservation_id,
                                new_start,
                                new_end
                            )

                            columns = [
                                column[0]
                                for column in cursor.description
                            ]

                            result = dict(
                                zip(columns, cursor.fetchone())
                            )

                        result["quote_key"] = quote_key

                        st.session_state["reschedule_quote"] = result

                    except pyodbc.Error as error:

                        show_reschedule_error(error)

                quote = st.session_state.get("reschedule_quote")

                if quote and quote["quote_key"] == quote_key:

                    st.success("הבקתות זמינות בתאריכים החדשים")

                    col1, col2, col3 = st.columns(3)

                    col1.metric(
                        "מחיר מקורי",
                        f"₪{quote['old_price']:,.2f}"
                    )

                    col2.metric(
                        "מחיר חדש",
                        f"₪{quote['new_price']:,.2f}"
                    )

                    col3.metric(
                        "יתרה חדשה לתשלום",
                        f"₪{quote['remaining_balance']:,.2f}"
                    )

                    st.info(
                        f"סכום ששולם ונשמר: "
                        f"₪{quote['total_paid']:,.2f}"
                    )

                    if selected["status"] == "Confirmed":

                        st.caption(
                            f"משימת הניקיון תעודכן לתאריך "
                            f"{new_end:%d/%m/%Y}"
                        )

                    confirmed = st.checkbox(
                        f"אני מאשרת את שינוי התאריכים "
                        f"בהזמנה מספר {reservation_id}",
                        key=f"confirm_reschedule_{quote_key}_{quote['new_price']}"
                    )

                    if st.button(
                        "שמירת שינוי תאריכים",
                        type="primary",
                        disabled=not confirmed
                    ):

                        try:

                            with closing(get_connection()) as connection:

                                connection.autocommit = True
                                cursor = connection.cursor()

                                cursor.execute("""
                                    EXEC dbo.usp_RescheduleReservation
                                        @reservation_id=?,
                                        @check_in=?,
                                        @check_out=?,
                                        @save=1,
                                        @expected_price=?,
                                        @expected_old_check_in=?,
                                        @expected_old_check_out=?
                                """,
                                    reservation_id,
                                    new_start,
                                    new_end,
                                    quote["new_price"],
                                    old_start,
                                    old_end
                                )

                            st.session_state.pop(
                                "reschedule_quote", None
                            )

                            st.session_state["reservation_message"] = (
                                f"תאריכי הזמנה מספר {reservation_id} "
                                "עודכנו בהצלחה!"
                            )

                            st.rerun()

                        except pyodbc.Error as error:

                            show_reschedule_error(error)

        elif action is not None:

            if st.button(
                f"{action} מספר {reservation_id}",
                type="primary",
                disabled=not can_submit,
                key=f"update_{reservation_id}_{action}"
            ):

                try:

                    procedures = {
                        "אישור הזמנה":
                            "EXEC dbo.usp_ConfirmReservation ?",
                        "ביטול הזמנה":
                            "EXEC dbo.usp_CancelReservation ?",
                        "השלמת הזמנה":
                            "EXEC dbo.usp_CompleteReservation ?"
                    }

                    messages = {
                        "אישור הזמנה": "אושרה",
                        "ביטול הזמנה": "בוטלה",
                        "השלמת הזמנה": "הושלמה"
                    }

                    with closing(get_connection()) as connection:

                        connection.autocommit = True
                        cursor = connection.cursor()

                        cursor.execute(
                            procedures[action],
                            (reservation_id,)
                        )

                        while cursor.nextset():
                            pass

                    st.session_state["reservation_message"] = (
                        f"הזמנה מספר {reservation_id} "
                        f"{messages[action]} בהצלחה!"
                    )

                    st.rerun()

                except pyodbc.Error as error:

                    st.error(
                        f"לא ניתן לעדכן את ההזמנה: {error}"
                    )

    st.divider()

    st.subheader("רשימת הזמנות")

    show_table(df)


# Payments
elif page == "תשלומים ויתרות":

    from datetime import date
    from decimal import Decimal
    import pyodbc

    st.title("תשלומים ויתרות")

    st.subheader("קליטת תשלום חדש")

    reservations = load_data("""
        SELECT
            r.reservation_id,
            c.customer_name,
            r.total_price,
            COALESCE(SUM(p.amount), 0) AS total_paid,
            r.total_price - COALESCE(SUM(p.amount), 0)
                AS remaining_balance
        FROM dbo.Reservations r
        JOIN dbo.Customers c
            ON r.customer_id = c.customer_id
        LEFT JOIN dbo.Payments p
            ON r.reservation_id = p.reservation_id
        WHERE r.status IN ('Pending', 'Confirmed', 'Completed')
        GROUP BY
            r.reservation_id,
            c.customer_name,
            r.total_price
        HAVING r.total_price - COALESCE(SUM(p.amount), 0) > 0
        ORDER BY r.reservation_id
    """)

    methods = load_data("""
        SELECT DISTINCT payment_method
        FROM dbo.Payments
        WHERE payment_method IS NOT NULL
        ORDER BY payment_method
    """)

    if reservations.empty:

        st.info("אין הזמנות עם יתרה לתשלום")

    else:

        reservation_options = {
            int(row.reservation_id):
            f"{row.reservation_id} - {row.customer_name}"
            for row in reservations.itertuples()
        }

        reservation_id = st.selectbox(
            "בחירת הזמנה",
            options=list(reservation_options.keys()),
            format_func=lambda x: reservation_options[x]
        )

        selected = reservations[
            reservations["reservation_id"] == reservation_id
        ].iloc[0]

        col1, col2, col3 = st.columns(3)

        col1.metric(
            "מחיר ההזמנה",
            f"₪{selected['total_price']:,.2f}"
        )

        col2.metric(
            "סכום ששולם",
            f"₪{selected['total_paid']:,.2f}"
        )

        col3.metric(
            "יתרה לתשלום",
            f"₪{selected['remaining_balance']:,.2f}"
        )

        with st.form("payment_form", clear_on_submit=True):

            payment_date = st.date_input(
                "תאריך תשלום",
                value=date.today()
            )

            amount = st.number_input(
                "סכום התשלום",
                min_value=0.0,
                step=50.0,
                format="%.2f"
            )

            payment_types = {
                "Deposit": "מקדמה",
                "Final": "תשלום סופי"
            }

            payment_type = st.selectbox(
                "סוג תשלום",
                options=list(payment_types.keys()),
                format_func=lambda x: payment_types[x]
            )

            if not methods.empty:

                payment_method = st.selectbox(
                    "אמצעי תשלום",
                    methods["payment_method"].tolist()
                )

            else:

                payment_method = st.text_input("אמצעי תשלום")

            submitted = st.form_submit_button(
                "שמירת תשלום",
                type="primary"
            )

        if submitted:

            balance = Decimal(str(selected["remaining_balance"]))
            payment_amount = Decimal(str(amount))

            if payment_amount <= 0:

                st.error("סכום התשלום חייב להיות גדול מאפס")

            elif payment_amount > balance:

                st.error("סכום התשלום גבוה מהיתרה לתשלום")

            elif payment_type == "Final" and payment_amount != balance:

                st.error("תשלום סופי חייב לכסות את כל היתרה")

            elif not payment_method:

                st.error("יש לבחור אמצעי תשלום")

            else:

                try:

                    with closing(get_connection()) as connection:

                        connection.autocommit = True

                        cursor = connection.cursor()

                        cursor.execute(
                            "EXEC dbo.usp_AddPayment ?, ?, ?, ?, ?",
                            (
                                reservation_id,
                                payment_date,
                                payment_amount,
                                payment_type,
                                payment_method
                            )
                        )

                        while cursor.description is None:
                            if not cursor.nextset():
                                break

                        result = (
                            cursor.fetchone()
                            if cursor.description is not None
                            else None
                        )

                    if result is not None:

                        st.success(
                            "התשלום נשמר בהצלחה!"
                        )

                        st.info(
                            f"יתרה חדשה לתשלום: ₪{result.remaining_balance:,.2f}"
                        )

                    else:

                        st.info("יש לבדוק את טבלת התשלומים")

                except pyodbc.Error as error:

                    st.error(f"לא ניתן לשמור את התשלום: {error}")

    st.divider()

    st.subheader("ריכוז תשלומים ויתרות")

    df = load_data("""
        SELECT *
        FROM dbo.vw_ReservationBalances
        ORDER BY reservation_id
    """)

    show_table(df)


# Cleaning
elif page == "משימות ניקיון":

    import pyodbc

    st.title("משימות ניקיון")

    if "cleaning_message" in st.session_state:
        st.success(st.session_state.pop("cleaning_message"))
    df = load_data("""
        SELECT v.*,
            CASE
                WHEN r.check_out > CAST(GETDATE() AS DATE)
                THEN 1
                ELSE 0
            END AS completion_blocked
        FROM dbo.vw_PendingCleaningTasks AS v
        JOIN dbo.CleaningTasks AS ct
            ON v.cleaning_id = ct.cleaning_id
        LEFT JOIN dbo.Reservations AS r
            ON ct.reservation_id = r.reservation_id
        ORDER BY v.scheduled_date
    """)
    st.metric("משימות ניקיון פתוחות", len(df))

    if df.empty:
        st.success("אין משימות ניקיון פתוחות!")

    else:
        for _, task in df.iterrows():

            cleaning_id = int(task["cleaning_id"])

            with st.container(border=True):

                st.subheader(f"🏡 {task['cabin_name']}")

                cleaning_date = pd.to_datetime(
                    task["scheduled_date"]
                ).strftime("%d/%m/%Y")

                st.write(f"תאריך ניקיון: {cleaning_date}")
                if pd.notna(task["assigned_to"]):
                    st.write(f"אחראית: {task['assigned_to']}")

                if pd.notna(task["notes"]):
                    st.write(task["notes"])

                completion_blocked = bool(task["completion_blocked"])

                if completion_blocked:
                    st.caption("טרם הגיע תאריך יציאת האורחים")

                if st.button(
                    "✓ סימון הבקתה כנקייה",
                    key=f"cleaning_{cleaning_id}",
                    type="primary",
                    disabled=completion_blocked
                ):
                    try:
                        with closing(get_connection()) as connection:
                            connection.autocommit = True
                            cursor = connection.cursor()

                            cursor.execute(
                                "EXEC dbo.usp_CompleteCleaningTask @cleaning_id = ?",
                                cleaning_id
                            )

                        st.session_state["cleaning_message"] = (
                            f"הניקיון של {task['cabin_name']} הושלם בהצלחה!"
                        )

                        st.rerun()

                    except pyodbc.Error:
                        st.error("לא ניתן לעדכן את המשימה. נסי שוב.")
# Availability Blocks
elif page == "ניהול חסימות":

    from datetime import date, timedelta

    st.title("ניהול חסימות")

    if "block_message" in st.session_state:
        st.success(st.session_state.pop("block_message"))

    cabins = load_data("""
        SELECT cabin_id, cabin_name
        FROM dbo.Cabins
        WHERE is_active = 1
        ORDER BY cabin_id
    """)

    blocks = load_data("""
        SELECT
            b.block_id,
            c.cabin_name,
            b.start_date,
            b.end_date,
            b.reason,
            b.notes,
            CASE
                WHEN b.end_date <= CAST(GETDATE() AS DATE)
                    THEN N'הסתיימה'
                WHEN b.start_date > CAST(GETDATE() AS DATE)
                    THEN N'עתידית'
                ELSE N'פעילה'
            END AS block_status
        FROM dbo.AvailabilityBlocks AS b
        INNER JOIN dbo.Cabins AS c
            ON b.cabin_id = c.cabin_id
        ORDER BY b.start_date, c.cabin_name
    """)

    current = blocks[
        blocks["block_status"] != "הסתיימה"
    ].copy()

    history = blocks[
        blocks["block_status"] == "הסתיימה"
    ].copy()

    def show_block_table(data):

        display = data.copy()

        for column in ["start_date", "end_date"]:
            display[column] = pd.to_datetime(
                display[column]
            ).dt.strftime("%d/%m/%Y")

        display = display.rename(columns={
            "block_id": "מספר חסימה",
            "cabin_name": "בקתה",
            "start_date": "תחילת חסימה",
            "end_date": "חזרה לזמינות",
            "reason": "סיבת חסימה",
            "notes": "הערות",
            "block_status": "סטטוס"
        })

        st.dataframe(
            display.iloc[:, ::-1],
            hide_index=True,
            use_container_width=True
        )

    col1, col2 = st.columns(2)

    col1.metric(
        "חסימות פעילות היום",
        int((current["block_status"] == "פעילה").sum())
    )

    col2.metric(
        "חסימות עתידיות",
        int((current["block_status"] == "עתידית").sum())
    )

    st.subheader("יצירת חסימה חדשה")

    if cabins.empty:

        st.info("אין בקתות פעילות לחסימה")

    else:

        cabin_options = {
            int(row["cabin_id"]): row["cabin_name"]
            for _, row in cabins.iterrows()
        }

        with st.form("new_block_form"):

            cabin_id = st.selectbox(
                "בחרי בקתה",
                list(cabin_options.keys()),
                format_func=lambda x: cabin_options[x]
            )

            col1, col2 = st.columns(2)

            start_date = col1.date_input(
                "תחילת חסימה",
                value=date.today(),
                min_value=date.today(),
                format="DD/MM/YYYY"
            )

            end_date = col2.date_input(
                "תאריך חזרה לזמינות",
                value=date.today() + timedelta(days=1),
                min_value=date.today() + timedelta(days=1),
                format="DD/MM/YYYY"
            )

            reason = st.selectbox(
                "סיבת החסימה",
                [
                    "תחזוקה",
                    "שיפוצים",
                    "שימוש משפחתי",
                    "מצב ביטחוני",
                    "אחר"
                ]
            )

            notes = st.text_area(
                "הערות",
                max_chars=250
            )

            submitted = st.form_submit_button(
                "חסימת בקתה",
                type="primary"
            )

        if submitted:

            if end_date <= start_date:
                st.error("תאריך החזרה לזמינות חייב להיות אחרי תחילת החסימה")

            else:
                try:
                    with closing(get_connection()) as connection:

                        connection.autocommit = True
                        cursor = connection.cursor()

                        cursor.execute("""
                            EXEC dbo.usp_AddAvailabilityBlock
                                @cabin_id=?,
                                @start_date=?,
                                @end_date=?,
                                @reason=?,
                                @notes=?
                        """,
                            cabin_id,
                            start_date,
                            end_date,
                            reason,
                            notes.strip() or None
                        )

                    st.session_state["block_message"] = (
                        "הבקתה נחסמה בהצלחה"
                    )

                    st.rerun()

                except Exception as error:

                    if "50054" in str(error):
                        st.error(
                            "קיימת הזמנה לבקתה בתאריכים שנבחרו"
                        )

                    elif "50055" in str(error):
                        st.error(
                            "קיימת חסימה חופפת בתאריכים שנבחרו"
                        )

                    else:
                        st.error(
                            "לא ניתן ליצור את החסימה כרגע"
                        )

    st.divider()

    st.subheader("חסימות פעילות ועתידיות")

    if current.empty:

        st.info("אין חסימות פעילות או עתידיות")

    else:

        show_block_table(current)

        st.subheader("שחרור חסימה")

        block_options = {
            int(row["block_id"]):
            f'{row["cabin_name"]} | '
            f'{pd.to_datetime(row["start_date"]):%d/%m/%Y} - '
            f'{pd.to_datetime(row["end_date"]):%d/%m/%Y} | '
            f'{row["reason"]}'
            for _, row in current.iterrows()
        }

        selected_block = st.selectbox(
            "בחרי חסימה לשחרור",
            list(block_options.keys()),
            index=None,
            placeholder="יש לבחור חסימה",
            format_func=lambda x: block_options[x],
            key="release_block_selection"
        )

        confirmed = False

        if selected_block is not None:

            st.warning(
                f"החסימה שתשוחרר: {block_options[selected_block]}"
            )

            confirmed = st.checkbox(
                f"אני מאשרת את שחרור חסימה מספר {selected_block}",
                key=f"confirm_release_{selected_block}"
            )

        if st.button(
            "שחרור חסימה",
            disabled=selected_block is None or not confirmed
        ):

            try:
                with closing(get_connection()) as connection:

                    connection.autocommit = True
                    cursor = connection.cursor()

                    cursor.execute("""
                        EXEC dbo.usp_ReleaseAvailabilityBlock
                            @block_id=?
                    """, selected_block)

                st.session_state["block_message"] = (
                    "החסימה שוחררה בהצלחה"
                )

                st.rerun()

            except Exception:
                st.error("לא ניתן לשחרר את החסימה כרגע")

    with st.expander("היסטוריית חסימות"):

        if history.empty:
            st.info("אין חסימות היסטוריות")
        else:
            show_block_table(history)
# Pricing
elif page == "ניהול מחירים":

    from datetime import date
    from decimal import Decimal

    st.title("ניהול מחירים")

    if "pricing_message" in st.session_state:
        st.success(st.session_state.pop("pricing_message"))

    rates = load_data("""
        SELECT *
        FROM dbo.Pricing
        ORDER BY priority, start_date
    """)

    rate_types = {
        "Weekday": "אמצע שבוע",
        "Weekend": "סוף שבוע",
        "Season": "עונה מיוחדת",
        "Holiday": "חג / תקופה מיוחדת"
    }

    priority_types = {
        1: "Weekday",
        2: "Weekend",
        3: "Season",
        4: "Holiday"
    }

    st.subheader("מחירון קיים")

    display = rates.copy()

    display["rate_type"] = display["priority"].map(
        priority_types
    ).map(rate_types)

    display["start_date"] = pd.to_datetime(
        display["start_date"]
    ).dt.strftime("%d/%m/%Y")

    display["end_date"] = pd.to_datetime(
        display["end_date"]
    ).dt.strftime("%d/%m/%Y")

    display["nightly_price"] = display["nightly_price"].apply(
        lambda x: f"₪{x:,.2f}"
    )

    display = display[
        [
            "period_name",
            "rate_type",
            "start_date",
            "end_date",
            "nightly_price"
        ]
    ].rename(columns={
        "period_name": "שם התקופה",
        "rate_type": "סוג תעריף",
        "start_date": "מתאריך",
        "end_date": "עד תאריך",
        "nightly_price": "מחיר ללילה"
    })

    st.dataframe(
        display.iloc[:, ::-1],
        hide_index=True,
        use_container_width=True
    )

    st.divider()

    st.subheader("עדכון והוספת מחירים")

    mode = st.radio(
        "בחרי פעולה",
        ["עדכון תעריף קיים", "הוספת תעריף חדש"],
        horizontal=True
    )

    selected_id = None
    default_name = ""
    default_start = date.today()
    default_end = date.today()
    default_price = 0.0
    default_type = "Weekday"

    if mode == "עדכון תעריף קיים":

        if rates.empty:
            st.info("אין תעריפים קיימים לעדכון")
            st.stop()

        options = {
            int(row["pricing_id"]):
            f'{row["period_name"]} - ₪{row["nightly_price"]:,.2f}'
            for _, row in rates.iterrows()
        }

        selected_id = st.selectbox(
            "בחרי תעריף לעדכון",
            list(options.keys()),
            format_func=lambda x: options[x]
        )

        selected = rates[
            rates["pricing_id"] == selected_id
        ].iloc[0]

        default_name = selected["period_name"]
        default_start = pd.to_datetime(selected["start_date"]).date()
        default_end = pd.to_datetime(selected["end_date"]).date()
        default_price = float(selected["nightly_price"])
        default_type = priority_types[int(selected["priority"])]

    form_id = selected_id if selected_id is not None else "new"

    with st.form(f"pricing_form_{form_id}"):

        period_name = st.text_input(
            "שם התקופה",
            value=default_name,
            max_chars=50,
            key=f"pricing_name_{form_id}"
        )

        rate_type = st.selectbox(
            "סוג תעריף",
            list(rate_types.keys()),
            index=list(rate_types.keys()).index(default_type),
            format_func=lambda x: rate_types[x],
            key=f"pricing_type_{form_id}"
        )

        col1, col2 = st.columns(2)

        start_date = col1.date_input(
            "מתאריך",
            value=default_start,
            format="DD/MM/YYYY",
            key=f"pricing_start_{form_id}"
        )

        end_date = col2.date_input(
            "עד תאריך",
            value=default_end,
            format="DD/MM/YYYY",
            key=f"pricing_end_{form_id}"
        )

        nightly_price = st.number_input(
            "מחיר ללילה לבקתה בשקלים",
            min_value=0.0,
            max_value=999999.99,
            value=default_price,
            step=50.0,
            format="%.2f",
            key=f"pricing_price_{form_id}"
        )

        submitted = st.form_submit_button(
            "שמירת תעריף",
            type="primary"
        )

    if submitted:

        if not period_name.strip():
            st.error("יש להזין שם לתקופה")

        elif end_date < start_date:
            st.error("טווח התאריכים אינו תקין")

        elif nightly_price <= 0:
            st.error("יש להזין מחיר גדול מאפס")

        else:
            try:
                with closing(get_connection()) as connection:

                    connection.autocommit = True
                    cursor = connection.cursor()

                    cursor.execute("""
                        EXEC dbo.usp_SavePricing
                            @period_name=?,
                            @start_date=?,
                            @end_date=?,
                            @rate_type=?,
                            @nightly_price=?,
                            @pricing_id=?
                    """,
                        period_name.strip(),
                        start_date,
                        end_date,
                        rate_type,
                        Decimal(str(nightly_price)),
                        selected_id
                    )

                st.session_state["pricing_message"] = (
                    "התעריף נשמר בהצלחה"
                )

                st.rerun()

            except Exception as error:

                if "50045" in str(error):
                    st.error(
                        "כבר קיים תעריף מאותו סוג בטווח התאריכים שנבחר"
                    )
                else:
                    st.error("לא ניתן לשמור את התעריף כרגע")

    st.caption(
        "עדכון המחירון אינו משנה מחירים של הזמנות שכבר נשמרו."
    )
# Expenses
elif page == "הוצאות":

    from datetime import date
    from decimal import Decimal
    import pyodbc

    st.title("ניהול הוצאות")

    st.subheader("הוספת הוצאה חדשה")

    with st.form("expense_form", clear_on_submit=True):

        expense_date = st.date_input(
            "תאריך ההוצאה",
            value=date.today(),
            format="DD/MM/YYYY"
        )

        category = st.selectbox(
            "קטגוריה",
            [
                "חשמל ומים",
                "ניקיון",
                "תחזוקה",
                "שיווק",
                "מוצרי אירוח"
            ]
        )

        amount = st.number_input(
            "סכום ההוצאה בשקלים",
            min_value=0.0,
            max_value=999999.99,
            step=10.0,
            format="%.2f"
        )

        description = st.text_input(
            "תיאור ההוצאה (לא חובה)",
            max_chars=100
        )

        submitted = st.form_submit_button(
            "שמירת הוצאה",
            type="primary"
        )

    if submitted:

        if amount <= 0:
            st.error("יש להזין סכום גדול מאפס")

        else:
            try:
                with closing(get_connection()) as connection:
                    cursor = connection.cursor()

                    cursor.execute("""
                        INSERT INTO dbo.Expenses
                        (
                            expense_date,
                            category,
                            amount,
                            description
                        )
                        VALUES (?, ?, ?, ?)
                    """,
                        expense_date,
                        category,
                        Decimal(str(amount)),
                        description.strip()
                    )

                    connection.commit()

                st.success("ההוצאה נשמרה בהצלחה!")

            except pyodbc.Error:
                st.error("לא ניתן לשמור את ההוצאה. נסי שוב.")

    st.divider()

    df = load_data("""
        SELECT expense_date, category,
               amount, description
        FROM dbo.Expenses
        ORDER BY expense_date DESC, expense_id DESC
    """)

    today = date.today()

    df["expense_date"] = pd.to_datetime(df["expense_date"])

    monthly = df[
        (df["expense_date"].dt.year == today.year) &
        (df["expense_date"].dt.month == today.month)
    ]

    monthly_total = monthly["amount"].sum()

    st.metric(
        "סך ההוצאות החודש",
        f"₪{monthly_total:,.2f}"
    )

    st.subheader("היסטוריית הוצאות")

    display = df.copy()

    display["expense_date"] = (
        display["expense_date"].dt.strftime("%d/%m/%Y")
    )

    display = display.fillna("")

    display = display.rename(columns={
        "expense_date": "תאריך",
        "category": "קטגוריה",
        "amount": "סכום בשקלים",
        "description": "תיאור ההוצאה"
    })

    st.dataframe(display.iloc[:, ::-1], hide_index=True)

    with st.expander("סיכום הוצאות לפי קטגוריה - כל התקופות"):

        summary = load_data("""
            SELECT *
            FROM vw_ExpensesByCategory
            ORDER BY total_expenses DESC
        """)

        show_table(summary)

# Marketing
elif page == "מקורות שיווק":

    import altair as alt

    st.title("ביצועי מקורות שיווק")

    df = load_data("""
        SELECT *
        FROM vw_MarketingPerformance
        ORDER BY booking_value DESC
    """)

    st.caption(
        "הנתונים כוללים הזמנות מאושרות והזמנות שהושלמו, בכל התקופות."
    )

    if df.empty:

        st.info("אין עדיין נתוני שיווק להצגה")

    else:

        df["booking_value"] = pd.to_numeric(
            df["booking_value"]
        )

        df["total_reservations"] = pd.to_numeric(
            df["total_reservations"]
        )

        total_bookings = df["total_reservations"].sum()
        total_value = df["booking_value"].sum()

        avg_value = (
            total_value / total_bookings
            if total_bookings > 0 else 0
        )

        col1, col2, col3 = st.columns(3)

        col1.metric(
            "מספר הזמנות",
            int(total_bookings)
        )

        col2.metric(
            "שווי הזמנות כולל",
            f"₪{total_value:,.2f}"
        )

        col3.metric(
            "שווי הזמנה ממוצע",
            f"₪{avg_value:,.2f}"
        )

        st.divider()

        st.subheader("שווי הזמנות לפי מקור שיווק")

        value_chart = alt.Chart(df).mark_bar(
            color="#4F7855"
        ).encode(
            x=alt.X(
                "booking_value:Q",
                title="שווי הזמנות בשקלים"
            ),
            y=alt.Y(
                "marketing_source:N",
                title=None,
                sort="-x"
            ),
            tooltip=[
                alt.Tooltip(
                    "marketing_source:N",
                    title="מקור שיווק"
                ),
                alt.Tooltip(
                    "booking_value:Q",
                    title="שווי הזמנות",
                    format=",.2f"
                )
            ]
        ).properties(height=250)

        value_labels = value_chart.mark_text(
            align="right",
            dx=-12,
            color="white",
            fontSize=16,
            fontWeight="bold"
        ).encode(
            text=alt.Text("booking_value:Q", format=",.2f")
        )

        st.altair_chart(
            value_chart + value_labels,
            use_container_width=True
        )

        st.subheader("מספר הזמנות לפי מקור שיווק")

        bookings_chart = alt.Chart(df).mark_bar(
            color="#9C8064"
        ).encode(
            x=alt.X(
                "total_reservations:Q",
                title="מספר הזמנות",
                axis=alt.Axis(tickMinStep=1)
            ),
            y=alt.Y(
                "marketing_source:N",
                title=None,
                sort="-x"
            ),
            tooltip=[
                alt.Tooltip(
                    "marketing_source:N",
                    title="מקור שיווק"
                ),
                alt.Tooltip(
                    "total_reservations:Q",
                    title="מספר הזמנות"
                )
            ]
        ).properties(height=250)

        bookings_labels = bookings_chart.mark_text(
            align="right",
            dx=-12,
            color="#281E16",
            fontSize=16,
            fontWeight="bold"
        ).encode(
            text=alt.Text("total_reservations:Q", format="d")
        )

        st.altair_chart(
            bookings_chart + bookings_labels,
            use_container_width=True
        )

        with st.expander("פירוט נתוני שיווק"):

            show_table(df)
elif page == "בדיקת זמינות":

    from datetime import date

    st.title("בדיקת זמינות וחישוב מחיר")

    col1, col2 = st.columns(2)

    check_in = col1.date_input(
        "תאריך כניסה",
        value=date(2027, 1, 10)
    )

    check_out = col2.date_input(
        "תאריך יציאה",
        value=date(2027, 1, 12)
    )

    cabin_count = st.selectbox(
        "מספר בקתות מבוקש",
        [1, 2, 3]
    )

    if st.button("בדיקת זמינות וחישוב מחיר", type="primary"):

        if check_out <= check_in:
            st.error("תאריך היציאה חייב להיות אחרי תאריך הכניסה")

        else:

            with closing(get_connection()) as connection:

                cursor = connection.cursor()

                cursor.execute(
                    "EXEC usp_CheckAvailability ?, ?",
                    (check_in, check_out)
                )

                available = cursor.fetchall()

                if available:

                    st.success(f"נמצאו {len(available)} בקתות פנויות")

                    for cabin in available:
                        st.write(f"🏡 {cabin.cabin_name}")

                else:
                    st.warning("אין בקתות פנויות בתאריכים שנבחרו")

                if len(available) >= cabin_count:

                    cursor.execute(
                        "EXEC usp_CalculateBookingPrice ?, ?, ?",
                        (check_in, check_out, cabin_count)
                    )

                    price = cursor.fetchone()

                    if price is not None and price.missing_rates == 0 and price.total_booking_price is not None:

                        st.subheader("סיכום מחיר האירוח")

                        m1, m2, m3 = st.columns(3)

                        m1.metric("מספר לילות", price.total_nights)

                        m2.metric("מספר בקתות", cabin_count)

                        m3.metric(
                            "מחיר כולל",
                            f"₪{price.total_booking_price:,.2f}"
                        )

                    else:
                        st.warning("חסר תעריף עבור חלק מהתאריכים")

                elif available:
                    st.warning("אין מספיק בקתות פנויות")

elif page == "יצירת הזמנה":

    from datetime import date
    import pyodbc

    st.title("יצירת הזמנה חדשה")

    customers = load_data("""
        SELECT customer_id, customer_name, phone
        FROM dbo.Customers
        ORDER BY customer_name
    """)

    sources = load_data("""
        SELECT source_id, source_name
        FROM dbo.MarketingSources
        ORDER BY source_name
    """)

    customer_options = {
        int(row.customer_id): f"{row.customer_name} | {row.phone}"
        for row in customers.itertuples()
    }

    source_options = {
        int(row.source_id): row.source_name
        for row in sources.itertuples()
    }

    source_options[None] = "לא נבחר"

    st.subheader("פרטי הלקוח")

    customer_id = st.selectbox(
        "בחירת לקוח קיים",
        options=list(customer_options.keys()),
        format_func=lambda x: customer_options[x]
    )

    source_id = st.selectbox(
        "מקור שיווק",
        options=list(source_options.keys()),
        format_func=lambda x: source_options[x]
    )

    st.subheader("פרטי האירוח")

    col1, col2 = st.columns(2)

    check_in = col1.date_input(
        "תאריך כניסה",
        value=date(2027, 1, 10)
    )

    check_out = col2.date_input(
        "תאריך יציאה",
        value=date(2027, 1, 12)
    )

    if check_out <= check_in:

        st.error("תאריך היציאה חייב להיות אחרי תאריך הכניסה")

    else:

        with closing(get_connection()) as connection:

            cursor = connection.cursor()

            cursor.execute(
                "EXEC dbo.usp_CheckAvailability ?, ?",
                (check_in, check_out)
            )

            available = cursor.fetchall()

        cabin_options = {
            int(row.cabin_id): row.cabin_name
            for row in available
        }

        if not cabin_options:

            st.warning("אין בקתות פנויות בתאריכים שנבחרו")

        else:

            selected_cabins = st.multiselect(
                "בחירת בקתות פנויות",
                options=list(cabin_options.keys()),
                format_func=lambda x: cabin_options[x]
            )

            if st.button("שמירת הזמנה", type="primary"):

                if not selected_cabins or customer_id is None:

                    st.warning("יש לבחור לקוח ולפחות בקתה אחת")

                else:

                    cabin_ids = selected_cabins + [None] * (
                        3 - len(selected_cabins)
                    )

                    try:

                        with closing(get_connection()) as connection:

                            connection.autocommit = True

                            cursor = connection.cursor()

                            cursor.execute(
                                """
                                EXEC dbo.usp_CreateReservation
                                    ?, ?, ?, ?, ?, ?, ?
                                """,
                                (
                                    customer_id,
                                    check_in,
                                    check_out,
                                    cabin_ids[0],
                                    cabin_ids[1],
                                    cabin_ids[2],
                                    source_id
                                )
                            )

                            while cursor.description is None:
                                if not cursor.nextset():
                                    break

                            result = (
                                cursor.fetchone()
                                if cursor.description is not None
                                else None
                            )

                        if result is not None:

                            st.success(
                                f"הזמנה מספר {result.new_reservation_id} נוצרה בהצלחה!"
                            )

                            st.metric(
                                "מחיר ההזמנה",
                                f"₪{result.total_price:,.2f}"
                            )

                            st.info("סטטוס ההזמנה: ממתינה לאישור")

                        else:
                            st.warning("יש לבדוק את רשימת ההזמנות")

                    except pyodbc.Error as error:

                        st.error(f"לא ניתן ליצור את ההזמנה: {error}")

elif page == "ניהול לקוחות":

    import pyodbc

    st.title("ניהול לקוחות")

    st.subheader("הוספת לקוח חדש")

    with st.form("new_customer"):

        customer_name = st.text_input(
            "שם מלא",
            max_chars=100
        )

        phone = st.text_input(
            "מספר טלפון",
            max_chars=20
        )

        address = st.text_input(
            "כתובת (לא חובה)",
            max_chars=200
        )

        submitted = st.form_submit_button(
            "שמירת לקוח",
            type="primary"
        )

    if submitted:

        if not customer_name.strip() or not phone.strip():

            st.warning("יש להזין שם מלא ומספר טלפון")

        else:

            try:

                with closing(get_connection()) as connection:

                    connection.autocommit = True

                    cursor = connection.cursor()

                    cursor.execute(
                        "EXEC dbo.usp_AddCustomer ?, ?, ?",
                        (
                            customer_name.strip(),
                            phone.strip(),
                            address.strip() or None
                        )
                    )

                    while cursor.description is None:
                        if not cursor.nextset():
                            break

                    result = (
                        cursor.fetchone()
                        if cursor.description is not None
                        else None
                    )

                if result is not None:

                    st.success(
                        f"לקוח מספר {result.new_customer_id} נוסף בהצלחה!"
                    )

                else:
                    st.info("יש לבדוק את רשימת הלקוחות")

            except pyodbc.Error as error:

                st.error(f"לא ניתן להוסיף את הלקוח: {error}")
        st.divider()

    if "customer_update_message" in st.session_state:

        st.success(
            st.session_state.pop("customer_update_message")
        )

    with st.expander("עריכת פרטי לקוח קיים"):

        customers = load_data("""
            SELECT customer_id, customer_name, phone, address
            FROM dbo.Customers
            ORDER BY customer_name
        """)

        if customers.empty:

            st.info("אין לקוחות לעריכה")

        else:

            customer_options = {
                int(row["customer_id"]):
                f'{row["customer_name"]} - מספר {row["customer_id"]}'
                for _, row in customers.iterrows()
            }

            edit_customer_id = st.selectbox(
                "בחרי לקוח לעריכה",
                list(customer_options.keys()),
                index=None,
                placeholder="יש לבחור לקוח",
                format_func=lambda x: customer_options[x]
            )

            if edit_customer_id is not None:

                selected_customer = customers[
                    customers["customer_id"] == edit_customer_id
                ].iloc[0]

                with st.form(f"edit_customer_{edit_customer_id}"):

                    edit_name = st.text_input(
                        "שם מלא",
                        value=selected_customer["customer_name"],
                        max_chars=100,
                        key=f"edit_name_{edit_customer_id}"
                    )

                    edit_phone = st.text_input(
                        "מספר טלפון",
                        value=str(selected_customer["phone"]),
                        max_chars=20,
                        key=f"edit_phone_{edit_customer_id}"
                    )

                    edit_address = st.text_input(
                        "כתובת (לא חובה)",
                        value=(
                            ""
                            if pd.isna(selected_customer["address"])
                            else selected_customer["address"]
                        ),
                        max_chars=200,
                        key=f"edit_address_{edit_customer_id}"
                    )

                    update_submitted = st.form_submit_button(
                        "שמירת פרטי לקוח",
                        type="primary"
                    )

                if update_submitted:

                    if not edit_name.strip() or not edit_phone.strip():

                        st.warning("יש להזין שם מלא ומספר טלפון")

                    else:

                        try:

                            with closing(get_connection()) as connection:

                                connection.autocommit = True
                                cursor = connection.cursor()

                                cursor.execute("""
                                    EXEC dbo.usp_UpdateCustomer
                                        @customer_id=?,
                                        @customer_name=?,
                                        @phone=?,
                                        @address=?
                                """,
                                    edit_customer_id,
                                    edit_name.strip(),
                                    edit_phone.strip(),
                                    edit_address.strip() or None
                                )

                            st.session_state["customer_update_message"] = (
                                f"פרטי לקוח מספר {edit_customer_id} "
                                "עודכנו בהצלחה!"
                            )

                            st.rerun()

                        except pyodbc.Error:

                            st.error("לא ניתן לעדכן את פרטי הלקוח כרגע")
    st.divider()

    st.subheader("רשימת לקוחות")

    df = load_data("""
        SELECT customer_id, customer_name, phone, address
        FROM dbo.Customers
        ORDER BY customer_name
    """)

    st.metric("סה״כ לקוחות", len(df))

    search = st.text_input("חיפוש לפי שם או מספר טלפון")

    if search.strip():

        df = df[
            df["customer_name"].str.contains(
                search.strip(),
                case=False,
                regex=False,
                na=False
            )
            |
            df["phone"].str.contains(
                search.strip(),
                regex=False,
                na=False
            )
        ]

    df = df.rename(columns={
        "customer_id": "מספר לקוח",
        "customer_name": "שם הלקוח",
        "phone": "טלפון",
        "address": "כתובת"
    })

    st.dataframe(df.iloc[:, ::-1], hide_index=True)




                 