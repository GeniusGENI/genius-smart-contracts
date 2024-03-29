const { CalendarResults, PackedCalendarSummarize } = require('../../../utils/structures.js');

const totalPpsResults = [

    {
        input: { startDay: 1, lastDayServed: 3, policy: 0 },
        expectedOutput: 3
    },
    {
        input: { startDay: 1, lastDayServed: 1, policy: 0 },
        expectedOutput: 1
    },
    {
        input: { startDay: 1, lastDayServed: 2, policy: 0 },
        expectedOutput: 2
    },
    {
        input: { startDay: 1, lastDayServed: 2, policy: 0 },
        expectedOutput: 2
    },

    {
        input: { startDay: 2, lastDayServed:7, policy: 0 },
        expectedOutput: 6
    },
    {
        input: { startDay: 1, lastDayServed: 10, policy: 0 },
        expectedOutput: 10
    },

    {
        input: { startDay: 1, lastDayServed: 12, policy: 0 },
        expectedOutput: 12
    },

    {
        input: { startDay: 5, lastDayServed: 15, policy: 1 },
        expectedOutput: 11
    },
    {
        input: { startDay: 5, lastDayServed: 12, policy: 1 },
        expectedOutput: 8
    },
    {
        input: { startDay: 1, lastDayServed: 100, policy: 1 },
        expectedOutput: 100
    },
    {
        input: { startDay: 1, lastDayServed: 123, policy: 1 },
        expectedOutput: 123
    },

    {
        input: { startDay: 10, lastDayServed: 123, policy: 1 },
        expectedOutput: 114
    },

    {
        input: { startDay: 9, lastDayServed: 11, policy: 1 },
        expectedOutput: 3
    },

    {
        input: { startDay: 9, lastDayServed: 99, policy: 1 },
        expectedOutput: 91
    },

    {
        input: { startDay: 100, lastDayServed: 113, policy: 1 },
        expectedOutput: 14
    },

    {
        input: { startDay: 1000, lastDayServed: 1002, policy: 1 },
        expectedOutput: 3
    },


    {
        input: { startDay: 1, lastDayServed: 1003, policy: 1 },
        expectedOutput: 1003
    },

    {
        input: { startDay: 1, lastDayServed: 1009, policy: 1 },
        expectedOutput: 1003
    },


];

const miningCalculationsResults = [
    {
        input: {
            mintNft: 1,
            summarizer: '0x0000000000000000000000000000000000000000',
            miningSupply: 1000,
            maxWork: 10,
            period: 1,
            reserveSupply: 500
        },
        expectedOutput: new CalendarResults(
            100, // minted
            10,  // shareRateInc
            1,   // numPeriods
            5    // premiumLevel
        )
    },
    {
        input: {
            mintNft: 0,
            summarizer: '0x0000000000000000000000000000000000000000',
            miningSupply: 2000,
            maxWork: 20,
            period: 1,
            reserveSupply: 1000
        },
        expectedOutput: new CalendarResults(
            200, // minted
            20,  // shareRateInc
            2,   // numPeriods
            10   // premiumLevel
        )
    },
];

const makeGeniusSummaryResults = [
    {
        input: new PackedCalendarSummarize(1, "0x0000000000000000000000000000000000000000", "1000000000000000000000", 1, 10, "500000000000000000000"),
        expectedOutput: {
            newPeriods: "1"
        }
    },
    {
        input: new PackedCalendarSummarize(0, "0x0000000000000000000000000000000000000000", "2000000000000000000000", 2, 10, "1000000000000000000000"),
        expectedOutput: {
            newPeriods: "2"
        }
    },
    {
        input: new PackedCalendarSummarize(0, "0x0000000000000000000000000000000000000000", "2000000000000000000000", 9, 10, "1000000000000000000000"),
        expectedOutput: {
            newPeriods: "9"
        }
    },
    {
        input: new PackedCalendarSummarize(0, "0x0000000000000000000000000000000000000000", "2000000000000000000000", 9, 10, "1000000000000000000000"),
        expectedOutput: {
            newPeriods: "9"
        }
    },
    {
        input: new PackedCalendarSummarize(1, "0x0000000000000000000000000000000000000000", "1500000000000000000000", 1, 100, "750000000000000000000"),
        expectedOutput: {
            newPeriods: "1"
        }
    },
    {
        input: new PackedCalendarSummarize(1, "0x0000000000000000000000000000000000000000", "1500000000000000000000", 1, 1000, "750000000000000000000"),
        expectedOutput: {
            newPeriods: "1"
        }
    }

];

const calculatePpsResults = [
    {
        input: {
            _policy: 0,
            _dayIndex: 1,
            _minted: "1000000000000000000",
            _revenue: "500000000000000000",
            _advShares: "2000000000000000000",
            _basicShares: "1000000000000000000"
        },
        expectedOutput: {
            pps: "250000000000000000"
        }
    },
    {
        input: {
            _policy: false,
            _dayIndex: 2,
            _minted: "2000000000000000000",
            _revenue: "1000000000000000000",
            _advShares: "4000000000000000000",
            _basicShares: "2000000000000000000"
        },
        expectedOutput: {
            pps: "250000000000000000"
        }
    },
    {
        input: {
            _policy: true,
            _dayIndex: 3,
            _minted: "1500000000000000000",
            _revenue: "750000000000000000",
            _advShares: "3000000000000000000",
            _basicShares: "1500000000000000000"
        },
        expectedOutput: {
            pps: "250000000000000000"
        }
    }
];


module.exports = {totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults};
