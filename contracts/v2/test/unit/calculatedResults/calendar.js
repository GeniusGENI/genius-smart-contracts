const { CalendarResults, PackedCalendarSummarize } = require('../../../utils/structures.js');

const totalPpsResults = [

    { input: { startDay: 1, lastDayServed: 3, policy: 0 }, expectedOutput: 3 },
    { input: { startDay: 1, lastDayServed: 1, policy: 0 }, expectedOutput: 1 },
    { input: { startDay: 1, lastDayServed: 2, policy: 0 }, expectedOutput: 2 },
    { input: { startDay: 1, lastDayServed: 2, policy: 0 }, expectedOutput: 2 },
    { input: { startDay: 2, lastDayServed:7, policy: 0 }, expectedOutput: 6 },
    { input: { startDay: 1, lastDayServed: 10, policy: 0 }, expectedOutput: 10 },
    { input: { startDay: 1, lastDayServed: 12, policy: 0 }, expectedOutput: 12 },
    { input: { startDay: 5, lastDayServed: 15, policy: 1 }, expectedOutput: 11 },
    { input: { startDay: 5, lastDayServed: 12, policy: 1 }, expectedOutput: 8 },
    { input: { startDay: 1, lastDayServed: 100, policy: 1 }, expectedOutput: 100 },
    { input: { startDay: 1, lastDayServed: 123, policy: 1 }, expectedOutput: 123 },
    { input: { startDay: 10, lastDayServed: 123, policy: 1 }, expectedOutput: 114 },
    { input: { startDay: 9, lastDayServed: 11, policy: 1 }, expectedOutput: 3 },
    { input: { startDay: 9, lastDayServed: 99, policy: 1 }, expectedOutput: 91 },
    { input: { startDay: 100, lastDayServed: 113, policy: 1 }, expectedOutput: 14 },
    { input: { startDay: 1000, lastDayServed: 1002, policy: 1 }, expectedOutput: 3 },
    { input: { startDay: 1, lastDayServed: 1003, policy: 1 }, expectedOutput: 1003 },
    { input: { startDay: 1, lastDayServed: 1009, policy: 1 }, expectedOutput: 1009 },
    { input: { startDay: 1, lastDayServed: 10, policy: 0 }, expectedOutput: 10 },
    { input: { startDay: 10, lastDayServed: 20, policy: 0 }, expectedOutput: 11 },
    { input: { startDay: 5, lastDayServed: 15, policy: 0 }, expectedOutput: 11 },
    { input: { startDay: 1, lastDayServed: 100, policy: 0 }, expectedOutput: 100 },
    { input: { startDay: 100, lastDayServed: 200, policy: 0 }, expectedOutput: 101 },
    { input: { startDay: 50, lastDayServed: 150, policy: 0 }, expectedOutput: 101 },
    { input: { startDay: 1, lastDayServed: 1000, policy: 0 }, expectedOutput: 1000 },
    { input: { startDay: 1000, lastDayServed: 2000, policy: 0 }, expectedOutput: 1001 },
    { input: { startDay: 500, lastDayServed: 1500, policy: 0 }, expectedOutput: 1001 },
    { input: { startDay: 10, lastDayServed: 100, policy: 0 }, expectedOutput: 91 },
    { input: { startDay: 100, lastDayServed: 1000, policy: 0 }, expectedOutput: 901 },
    { input: { startDay: 10, lastDayServed: 1000, policy: 0 }, expectedOutput: 991 },
    { input: { startDay: 444, lastDayServed: 4444, policy: 0 }, expectedOutput: 4001 },
    { input: { startDay: 4000, lastDayServed: 4444, policy: 0 }, expectedOutput: 445 },
    { input: { startDay: 2222, lastDayServed: 3333, policy: 0 }, expectedOutput: 1112 },
    { input: { startDay: 3210, lastDayServed: 4321, policy: 0 }, expectedOutput: 1112 },
    { input: { startDay: 123, lastDayServed: 456, policy: 0 }, expectedOutput: 334 },
    { input: { startDay: 789, lastDayServed: 987, policy: 0 }, expectedOutput: 199 },
    { input: { startDay: 1111, lastDayServed: 2222, policy: 0 }, expectedOutput: 1112 },
    { input: { startDay: 333, lastDayServed: 444, policy: 0 }, expectedOutput: 112 },
    { input: { startDay: 2, lastDayServed: 12, policy: 0 }, expectedOutput: 11 },
    { input: { startDay: 25, lastDayServed: 35, policy: 0 }, expectedOutput: 11 },
    { input: { startDay: 95, lastDayServed: 105, policy: 0 }, expectedOutput: 11 },
    { input: { startDay: 150, lastDayServed: 250, policy: 0 }, expectedOutput: 101 },
    { input: { startDay: 300, lastDayServed: 400, policy: 0 }, expectedOutput: 101 },
    { input: { startDay: 980, lastDayServed: 1080, policy: 0 }, expectedOutput: 101 },
    { input: { startDay: 2000, lastDayServed: 3000, policy: 0 }, expectedOutput: 1001 },
    { input: { startDay: 3500, lastDayServed: 4500, policy: 0 }, expectedOutput: 1001 },
    { input: { startDay: 111, lastDayServed: 222, policy: 0 }, expectedOutput: 112 },
    { input: { startDay: 333, lastDayServed: 666, policy: 0 }, expectedOutput: 334 },
    { input: { startDay: 777, lastDayServed: 888, policy: 0 }, expectedOutput: 112 },
    { input: { startDay: 1212, lastDayServed: 2323, policy: 0 }, expectedOutput: 1112 },
    { input: { startDay: 2424, lastDayServed: 3434, policy: 0 }, expectedOutput: 1011 },
    { input: { startDay: 404, lastDayServed: 808, policy: 0 }, expectedOutput: 405 },
    { input: { startDay: 909, lastDayServed: 1818, policy: 0 }, expectedOutput: 910 },
    { input: { startDay: 2020, lastDayServed: 3030, policy: 0 }, expectedOutput: 1011 },
    { input: { startDay: 4004, lastDayServed: 4440, policy: 0 }, expectedOutput: 437 },
    { input: { startDay: 1234, lastDayServed: 2345, policy: 0 }, expectedOutput: 1112 },
    { input: { startDay: 3456, lastDayServed: 4567, policy: 0 }, expectedOutput: 1112 },
    { input: { startDay: 5678, lastDayServed: 6789, policy: 0 }, expectedOutput: 1112 }
];

const miningCalculationsResults = [
    {
        input: {
            mintNft: 1,
            summarizer: '0x0000000000000000000000000000000000000000',
            miningSupply: 1000,
            maxWork: 3,
            period: 1,
            reserveSupply: 0
        },
        expectedOutput: new CalendarResults(
            357009114048730, // minted
            135914855054,  // shareRateInc
            3,   // numPeriods
            0    // premiumLevel
        )
    },

    {
        input: {
            mintNft: 1,
            summarizer: '0x0000000000000000000000000000000000000000',
            miningSupply: 1000,
            maxWork: 7,
            period: 1,
            reserveSupply: 0
        },
        expectedOutput: new CalendarResults(
            833213308944144, // minted
            317134661794,  // shareRateInc
            7,   // numPeriods
            0    // premiumLevel
        )
    },
    {
        input: {
            mintNft: 0,
            summarizer: '0x0000000000000000000000000000000000000000',
            miningSupply: 2000,
            maxWork: 20,
            period: 1,
            reserveSupply: 0
        },
        expectedOutput: new CalendarResults(
            833213308944144, // minted
            317134661794,  // shareRateInc
            7,   // numPeriods
            0   // premiumLevel
        )
    },
    {
        input: {
            mintNft: 1,
            summarizer: '0x0000000000000000000000000000000000000000',
            miningSupply: 99999,
            maxWork: 5,
            period: 1,
            reserveSupply: 0
        },
        expectedOutput: new CalendarResults(
            595083771536625, // minted
            226524758424,  // shareRateInc
            5,   // numPeriods
            0   // premiumLevel
        )
    }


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
            _policy: false,
            _dayIndex: 1,
            _minted: "1000000000000000000",
            _revenue: "500000000000000000",
            _advShares: "2000000000000000000",
            _basicShares: "1000000000000000000"
        },
        expectedOutput: {
            pps: "1180328084100073490000"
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
            pps: "1180333985799510985000"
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
            pps: "6909800657383484090000"
        }
    }
];


module.exports = {totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults};
